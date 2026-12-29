// 9.1.4 TLS 1.3 的 1-RTT 前向保密握手消息流、HKDF 密钥派生与 0-RTT 重放边界
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.90
  let lw = 8.95
  let rx = 9.30

  // 左侧主面板 TLS 1.3 1-RTT 握手
  rect((0, 0.08), (lw, 7.26), radius: 0.12, fill: grey.lighten(60%), stroke: 0.85pt + accent)
  content((lw / 2, 6.94), anchor: "center",
    small(text(fill: accent)[*TLS 1.3 的 `1-RTT` 前向保密握手与 HKDF 密钥派生*]))

  let cx = 1.26
  let sx = 7.69
  unit(draw, (0.24, 5.76), (2.28, 6.56),
    align(center)[#small[*客户端*]\ #tiny[临时私钥 $x$]], bg: white, c: accent, w: 0.8pt)
  unit(draw, (6.52, 5.76), (8.71, 6.56),
    align(center)[#small[*服务端*]\ #tiny[签名钥 $s k$ 与临时 $y$]], bg: white, c: accent, w: 0.8pt)

  line((cx, 5.76), (cx, 1.94), stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"))
  line((sx, 5.76), (sx, 1.94), stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"))

  // Flight 1
  line((cx + 0.08, 5.26), (sx - 0.08, 4.98), stroke: 0.85pt + accent, mark: arrow(accent))
  content(((cx + sx) / 2, 5.42), anchor: "center",
    tiny[`ClientHello` + 随机数 + 临时公钥 $X = g^x$])

  // Flight 2
  line((sx - 0.08, 4.22), (cx + 0.08, 3.94), stroke: 0.85pt + ok, mark: arrow(ok))
  content(((cx + sx) / 2, 4.40), anchor: "center",
    tiny(text(fill: ok)[`ServerHello` + $Y = g^y$（算 $Z = g^(x y)$ 派生握手密钥）]))
  content(((cx + sx) / 2, 3.74), anchor: "center",
    tiny(text(fill: ok)[密文发证书 + `Sign(TranscriptHash)` + `Finished`]))

  // Flight 3
  line((cx + 0.08, 2.86), (sx - 0.08, 2.58), stroke: 0.85pt + gold, mark: arrow(gold))
  content(((cx + sx) / 2, 3.04), anchor: "center",
    tiny(text(fill: gold)[验签证书与转录哈希，派生应用密钥，销毁临时私钥 $x$]))
  content(((cx + sx) / 2, 2.38), anchor: "center",
    tiny(text(fill: gold)[密文发 `Finished` + 首包业务请求（仅耗时 `1-RTT`）]))

  unit(draw, (0.24, 0.26), (lw - 0.24, 1.80),
    align(center)[#small(text(fill: ok)[*前向保密（Forward Secrecy）保证*])\
      #tiny[握手结束两端立即抹除临时私钥 $(x, y)$，攻击者即便录制全部历史密文\
        并在数年后窃得长期签名私钥 $s k$，仍无法反推 $Z = g^(x y)$ 解密旧会话]],
    bg: ok.lighten(92%), c: ok, w: 0.85pt)

  // 右侧两张安全机制与边界卡片
  unit(draw, (rx, 3.80), (W, 7.26),
    align(center)[#small(text(fill: accent)[*转录哈希与 HKDF 派生*])\
      #tiny[转录哈希对从首包起全部\ 握手报文求取累积摘要\
        服务端签名绑定完整转录\ 篡改密码套件必验签失败\
        共享秘密 $Z$ 经 `HKDF` 派生\ 双向隔离的流量 AEAD 密钥]],
    bg: accent.lighten(94%), c: accent, w: 0.85pt)

  unit(draw, (rx, 0.08), (W, 3.54),
    align(center)[#small(text(fill: warn)[*`0-RTT` 早数据重放边界*])\
      #tiny[恢复会话时凭预共享密钥\ 首包直接附带加密业务流\
        因尚未混入服务端新挑战\ 窃听者可截获并原样重放\
        `0-RTT` 严禁承载转账扣款\ 等非幂等状态写操作]],
    bg: warn.lighten(93%), c: warn, w: 0.85pt)
})
