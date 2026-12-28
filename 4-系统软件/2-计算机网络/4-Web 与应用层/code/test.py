"""验证 4.2.4 Web 与应用层配套代码功能与正文逐字一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import web_app_layer as wal

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 分层 DNS 迭代解析、CNAME 别名间接层追踪与多级 TTL 缓存截断验证
root_zone = {
    ("edu", "NS"): ("tld-edu", 86400),
    ("net", "NS"): ("tld-net", 86400),
}
zones = {
    "tld-edu": {("school.edu", "NS"): ("ns1.school.edu", 3600)},
    "tld-net": {("cdn.net", "NS"): ("ns1.cdn.net", 3600)},
    "ns1.school.edu": {
        ("www.school.edu", "CNAME"): ("edge.cdn.net", 120),
        ("api.school.edu", "A"): ("198.51.100.20", 60),
    },
    "ns1.cdn.net": {
        ("edge.cdn.net", "A"): ("203.0.113.88", 60),
    },
}
resolver = wal.IterativeDnsResolver(root_zone, zones)
# 冷启动解析 www.school.edu -> root(.edu) + tld(school.edu) + auth(CNAME) + root(.net) + tld(cdn.net) + auth(A) = 6 次查询
ip1, q_cold = resolver.resolve_a("www.school.edu", now_s=0.0)
# 10 秒后热缓存直接命中 -> 0 次网络查询
ip2, q_warm = resolver.resolve_a("www.school.edu", now_s=10.0)
# 70 秒后 edge.cdn.net 的 A 记录(TTL=60)过期，但 CNAME(120) 与 NS(3600/86400) 仍在保鲜期 -> 仅直询 ns1.cdn.net 1 次
ip3, q_partial = resolver.resolve_a("www.school.edu", now_s=70.0)
# 同域下新主机 api.school.edu 直接复用已缓存的 school.edu NS 授权 -> 跳过根与 TLD 仅需 1 次权威查询
ip4, q_sibling = resolver.resolve_a("api.school.edu", now_s=70.0)
report(
    "dns_iterative_cname_and_ttl_cache",
    ip1 == "203.0.113.88"
    and q_cold == 6
    and ip2 == ip1
    and q_warm == 0
    and q_partial == 1
    and ip4 == "198.51.100.20"
    and q_sibling == 1,
    f"cold={q_cold} warm={q_warm} partial={q_partial} sibling={q_sibling}",
)

# 2. 无丢包下 HTTP/2 与 HTTP/3 多路复用消除 HTTP/1.1 应用层队头阻塞验证
# 流 0 为 8 分块大文件，流 1/2/3 各为 1 分块短接口响应
no_loss = wal.simulate_http_hol_blocking([8, 1, 1, 1], rtt_ms=40.0, tx_ms=2.0, lost_pkt_indices=())
report(
    "http_multiplexing_eliminates_app_hol",
    no_loss["h1_ms"][1] > no_loss["h1_ms"][0]
    and no_loss["h2_ms"][1] < no_loss["h2_ms"][0]
    and no_loss["h3_ms"][1] < no_loss["h2_ms"][1],
    f"s1_h1={no_loss['h1_ms'][1]}ms s1_h2={no_loss['h2_ms'][1]}ms s1_h3={no_loss['h3_ms'][1]}ms",
)

# 3. 首包丢失下 HTTP/2 遭受 TCP 传输层队头阻塞冻结全流，而 HTTP/3 QUIC 严格隔离单流丢包
with_loss = wal.simulate_http_hol_blocking([8, 1, 1, 1], rtt_ms=40.0, tx_ms=2.0, lost_pkt_indices=(0,))
h2_s1_penalty = round(with_loss["h2_ms"][1] - no_loss["h2_ms"][1], 2)
h3_s1_penalty = round(with_loss["h3_ms"][1] - no_loss["h3_ms"][1], 2)
report(
    "http2_tcp_hol_vs_http3_quic_stream_isolation",
    h2_s1_penalty > 30.0
    and h3_s1_penalty == 0.0
    and with_loss["h3_ms"][1] < with_loss["h2_ms"][1] - 70.0,
    f"h2_s1_penalty=+{h2_s1_penalty}ms h3_s1_penalty=+{h3_s1_penalty}ms",
)

# 4. SSE (text/event-stream) 逐词元流式编码与跨 UTF-8 多字节边界碎片化增量解析验证
raw_sse = b"".join(
    [
        b": keep-alive comment\n\n",
        wal.format_sse_event('{"tok":"智能"}', event="token", event_id="1"),
        wal.format_sse_event('{"tok":"计算"}', event="token", event_id="2"),
        wal.format_sse_event("[DONE]", event="done", event_id="3"),
    ]
)
# 按每块 5 字节极端切片（必然切断中文 UTF-8 三字节编码与 \n\n 双换行分隔符）
frag_chunks = [raw_sse[i : i + 5] for i in range(0, len(raw_sse), 5)]
parsed_events = wal.parse_sse_stream(frag_chunks)
report(
    "sse_token_streaming_fragmented_utf8_parse",
    parsed_events
    == [
        ("token", '{"tok":"智能"}', "1"),
        ("token", '{"tok":"计算"}', "2"),
        ("done", "[DONE]", "3"),
    ],
    f"events={len(parsed_events)} last={parsed_events[-1]}",
)

# 5. 边缘 CDN 缓存 max-age 保鲜命中、ETag/If-None-Match 304 零载荷续期与版本更新回源验证
origin = wal.OriginServer()
payload_v1 = b"STATIC_BUNDLE_JS_" * 100  # 1700 B
payload_v2 = b"STATIC_BUNDLE_V2_" * 100  # 1700 B
origin.put_resource("/app.js", payload_v1, etag='"v1-a8c3"', max_age=60)
cdn = wal.EdgeCdnCache(origin)

b1, tag1 = cdn.fetch("/app.js", now_s=0.0)    # 首次冷未命中 -> ORIGIN_200 (+1700 B)
b2, tag2 = cdn.fetch("/app.js", now_s=25.0)   # 保鲜期内直接命中 -> EDGE_HIT (+0 B)
b3, tag3 = cdn.fetch("/app.js", now_s=65.0)   # 期满但 ETag 未变 -> REVALIDATED_304 (+0 B)
b4, tag4 = cdn.fetch("/app.js", now_s=90.0)   # 续期后再次保鲜命中 -> EDGE_HIT (+0 B)
origin.put_resource("/app.js", payload_v2, etag='"v2-f91d"', max_age=60)
b5, tag5 = cdn.fetch("/app.js", now_s=130.0)  # 期满且源站更新 -> ORIGIN_200 (+1700 B)
report(
    "cdn_max_age_and_etag_304_revalidation",
    (tag1, tag2, tag3, tag4, tag5)
    == ("ORIGIN_200", "EDGE_HIT", "REVALIDATED_304", "EDGE_HIT", "ORIGIN_200")
    and b1 == b2 == b3 == b4 == payload_v1
    and b5 == payload_v2
    and cdn.origin_body_bytes == len(payload_v1) + len(payload_v2),
    f"tags={(tag1, tag2, tag3, tag4, tag5)} origin_bytes={cdn.origin_body_bytes}",
)

# 6. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
srcs = [open(f, encoding="utf-8").read() for f in glob.glob("*.py")]
srcs += [re.sub(r"(\S)[ \t]+#.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md):
        continue
    for blk in re.findall(r"```python\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            report("verbatim_" + os.path.basename(md), False, blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
