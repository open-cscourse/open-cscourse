"""验证 8.3.2 预训练数据工程配套代码与正文一致性 python3 test.py"""
from __future__ import annotations

import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import pretrain_data_pipeline as pipe

ok = True


def report(name: str, cond: bool, detail: str = "") -> None:
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 启发式文档质量过滤（拦截重复行菜单农场与乱码符号页，放行正常技术长文）
good_article = (
    "分布式预训练数据流水线需要从原始互联网网页归档中抽取高信噪比正文。\n"
    "系统依次执行文本标签密度计算、高吞吐语种识别以及启发式统计阈值筛查。\n"
    "经过全局近似去重与基准评测集去污染后，干净词元按领域配比交付训练集群。"
)
seo_menu_spam = "\n".join(["首页 | 热门商品 | 点击领券 | 联系客服"] * 8)
symbol_garble = "$$$###@@@%%%^^^&&&***~~~|||\\\\\\<<<>>>" * 4

ok_good, st_good = pipe.evaluate_heuristic_quality(good_article)
ok_spam, st_spam = pipe.evaluate_heuristic_quality(seo_menu_spam)
ok_garb, st_garb = pipe.evaluate_heuristic_quality(symbol_garble)
report(
    "heuristic_quality_filter",
    ok_good and (not ok_spam) and (not ok_garb) and st_spam["dup_line_ratio"] > 0.7,
    f"good={ok_good} spam_dup={st_spam['dup_line_ratio']:.2f} garble_sym={st_garb['symbol_ratio']:.2f}",
)

# 2. 个人身份信息（PII）细粒度占位符替换（清除邮箱、手机号与密钥并保留周边代码语境）
raw_code_comment = (
    "请运维人员联系 admin.ops@corp-example.org 或拨打 13812345678，"
    "切勿在仓库硬编码密钥 sk-AbCdEfGhIjKlMnOpQrSt123456。"
)
scrubbed, pii_cnt = pipe.scrub_pii(raw_code_comment)
report(
    "pii_placeholder_scrubbing",
    pii_cnt == 3
    and "<EMAIL>" in scrubbed
    and "<PHONE>" in scrubbed
    and "<SECRET_KEY>" in scrubbed
    and "admin.ops" not in scrubbed
    and "13812345678" not in scrubbed
    and "sk-AbCdEf" not in scrubbed
    and "切勿在仓库硬编码密钥" in scrubbed,
    f"replaced={pii_cnt} text={scrubbed}",
)

# 3. 条带化 LSH 候选触发概率 S 曲线单调性、低相似假阳性抑制与阶跃拐点验证
BANDS, ROWS = 20, 5
tau = pipe.lsh_inflection_threshold(BANDS, ROWS)
grid_probs = [pipe.lsh_candidate_prob(k / 20.0, BANDS, ROWS) for k in range(21)]
strictly_mono = all(grid_probs[i] < grid_probs[i + 1] for i in range(20))
p_low = pipe.lsh_candidate_prob(0.20, BANDS, ROWS)
p_tau = pipe.lsh_candidate_prob(tau, BANDS, ROWS)
p_high = pipe.lsh_candidate_prob(0.85, BANDS, ROWS)
report(
    "lsh_scurve_properties",
    strictly_mono and 0.54 < tau < 0.56 and p_low < 0.01 and 0.62 < p_tau < 0.65 and p_high > 0.999,
    f"tau={tau:.3f} P(0.2)={p_low:.5f} P(tau)={p_tau:.3f} P(0.85)={p_high:.5f}",
)

# 4. MinHash + LSH 近似文档去重与并查集连通分量裁剪（近似改写聚簇合并、异主题文档零误杀）
base_doc = (
    "局部敏感哈希通过将最小哈希签名划分为多个定长条带，把两两平方级比较转化为线性哈希分桶。"
    "当两篇网页仅改动少量页脚时间戳或转载导语时，高杰卡德相似度使其以极高概率在至少一个条带碰撞。"
)
near_dup_1 = (
    "局部敏感哈希通过将最小哈希签名划分为多个定长条带，把两两平方级比较转化为线性哈希分桶。"
    "当两篇网页仅改动少量页脚日期或转载前缀时，高杰卡德相似度使其以极高概率在至少一个条带碰撞。"
)
near_dup_2 = base_doc + "（本文转载自技术周刊，保留所有排版格式）"
unrelated_math = (
    "在线性代数与数值优化中，共轭梯度法利用正交搜索方向在对称正定稀疏矩阵上快速求解线性方程组，"
    "避免了直接矩阵分解带来的巨额内存填充开销。"
)
unrelated_sys = (
    "现代固态硬盘内部的闪存转换层维护逻辑块地址到物理闪存页的映射表，"
    "并通过后台垃圾回收搬移有效页以回收可擦除闪存块。"
)

sim_near = pipe.jaccard_similarity(pipe.extract_char_ngrams(base_doc, 5), pipe.extract_char_ngrams(near_dup_1, 5))
sim_far = pipe.jaccard_similarity(pipe.extract_char_ngrams(base_doc, 5), pipe.extract_char_ngrams(unrelated_math, 5))

deduper = pipe.MinHashLSHDeduplicator(bands=20, rows=5, ngram_size=5, seed=7)
corpus_in = [
    ("doc_orig", base_doc),
    ("doc_rewrite", near_dup_1),
    ("doc_repost", near_dup_2),
    ("doc_math", unrelated_math),
    ("doc_ssd", unrelated_sys),
]
kept_docs, rep_map = deduper.deduplicate(corpus_in)
kept_ids = [d_id for d_id, _ in kept_docs]
report(
    "minhash_lsh_deduplication",
    sim_near > 0.75
    and sim_far < 0.05
    and kept_ids == ["doc_orig", "doc_math", "doc_ssd"]
    and rep_map["doc_rewrite"] == "doc_orig"
    and rep_map["doc_repost"] == "doc_orig",
    f"sim_near={sim_near:.2f} sim_far={sim_far:.3f} kept={kept_ids}",
)

# 5. 高阶 n-gram 基准评测集去污染（忽略大小写与标点差异精准拦截泄露原题，放行正常教材讲解）
bench_questions = [
    "Prove that for every prime p greater than three, p squared minus one is divisible by twenty four.",
    "在一个包含八张加速卡的节点内，全归约集合通信算子如何利用环形拓扑将总传输字节控制在两倍梯度体积以内。",
]
decontam = pipe.NgramDecontaminator(bench_questions, ngram_size=13)
leaked_forum_post = (
    "面试真题分享: prove that, for EVERY prime P greater than three; "
    "p squared minus one is divisible by twenty-four! 下面是详细推导。"
)
leaked_zh_blog = (
    "今日复习笔记整理，在一个包含八张加速卡的节点内，全归约集合通信算子如何利用环形拓扑"
    "将总传输字节控制在两倍梯度体积以内，答案见第三节。"
)
clean_textbook_note = (
    "环形全归约算法将梯度切分为与设备数相等的数据块，依次经历归约散射与全收集两个阶段完成参数同步。"
)
clean_out, dropped_ids = decontam.filter_corpus(
    [
        ("post_leak_en", leaked_forum_post),
        ("post_leak_zh", leaked_zh_blog),
        ("note_clean", clean_textbook_note),
    ]
)
report(
    "benchmark_ngram_decontamination",
    dropped_ids == ["post_leak_en", "post_leak_zh"] and [i for i, _ in clean_out] == ["note_clean"],
    f"dropped={dropped_ids} clean={[i for i, _ in clean_out]}",
)

# 6. 基于领域超额损失的动态配比重加权（自动上调高超额损失的代码与数学域权重，保持概率归一）
init_w = [0.60, 0.15, 0.10, 0.15]  # web, code, math, wiki
proxy_l = [2.45, 2.20, 2.60, 1.95]
ref_l = [2.40, 1.70, 1.90, 1.95]  # code (+0.50) 与 math (+0.70) 存在显著超额损失
new_w = pipe.reweight_domain_mixture(init_w, proxy_l, ref_l, step_size=1.5, smoothing=0.04)
report(
    "domain_mixture_reweighting",
    abs(sum(new_w) - 1.0) < 1e-9
    and new_w[1] > init_w[1]
    and new_w[2] > init_w[2]
    and new_w[0] < init_w[0]
    and all(w >= 0.01 for w in new_w),
    f"init={init_w} -> updated={[round(x, 4) for x in new_w]}",
)

# 7. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
srcs = [open(f, encoding="utf-8").read() for f in glob.glob("*.py")]
srcs += [re.sub(r"(\S)[ \t]+#.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md):
        continue
    for blk in re.findall(r"```python\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            report("verbatim_" + os.path.basename(md), False, blk.split("\n")[0])

sys.exit(0 if ok else 1)
