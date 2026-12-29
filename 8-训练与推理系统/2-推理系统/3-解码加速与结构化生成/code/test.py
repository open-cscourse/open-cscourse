#!/usr/bin/env python3
"""8.2.3 解码加速与结构化生成：自动化回归与统计等价性验证套件。"""

import json
import os
import random
import re
import sys

from speculative_decoding import (
    build_tree_mask,
    expected_speedup,
    sample_categorical,
    speculative_step,
    total_variation_acceptance,
    verify_greedy_tree,
)
from structured_mask import (
    JsonStatusGrammar,
    apply_bitmask,
    constrained_speculative_round,
    softmax,
)


def test_single_step_distribution_equivalence() -> None:
    """验证单步拒绝采样加残差重采样严格复现目标分布 p，且接受率等于 1 - D_TV(p, q)。"""
    q = [0.6, 0.2, 0.1, 0.1]
    p = [0.3, 0.4, 0.2, 0.1]
    alpha_theory = total_variation_acceptance(p, q)
    assert abs(alpha_theory - 0.7) < 1e-12, f"理论接受率计算偏差: {alpha_theory}"

    rng = random.Random(20260823)
    trials = 120_000
    counts = [0, 0, 0, 0]
    accepted_draft_hits = 0
    bonus_uniform = [0.25, 0.25, 0.25, 0.25]

    for _ in range(trials):
        x = sample_categorical(q, rng)
        out = speculative_step([q], [x], [p, bonus_uniform], rng)
        counts[out[0]] += 1
        if len(out) == 2:
            accepted_draft_hits += 1

    emp_probs = [c / trials for c in counts]
    l1_err = sum(abs(ep - tp) for ep, tp in zip(emp_probs, p))
    chi2 = sum(((c - trials * tp) ** 2) / (trials * tp) for c, tp in zip(counts, p))
    emp_alpha = accepted_draft_hits / trials

    # 自由度为 3 的卡方分布在 p=0.001 处临界值为 16.27
    assert l1_err < 0.008, f"单步采样 L1 误差过大: {l1_err:.5f}"
    assert chi2 < 16.27, f"单步采样卡方统计量异常: {chi2:.3f}"
    assert abs(emp_alpha - alpha_theory) < 0.006, f"实测接受率偏离理论值: {emp_alpha:.4f}"
    print(
        f"PASS 1: 单步无损投机采样分布等价性 (L1={l1_err:.5f}, chi2={chi2:.2f}, alpha={emp_alpha:.4f})"
    )


def test_multistep_markov_sequence_equivalence() -> None:
    """验证多轮草稿步数 gamma=3 的自回归序列联合分布与纯目标模型解码严格一致。"""
    target_trans = [
        [0.15, 0.45, 0.25, 0.15],
        [0.35, 0.15, 0.35, 0.15],
        [0.20, 0.30, 0.10, 0.40],
        [0.50, 0.20, 0.20, 0.10],
    ]
    draft_trans = [
        [0.25, 0.35, 0.20, 0.20],
        [0.25, 0.25, 0.30, 0.20],
        [0.30, 0.25, 0.15, 0.30],
        [0.40, 0.25, 0.20, 0.15],
    ]

    seq_len = 3
    gamma = 3
    trials = 100_000
    rng = random.Random(82302)

    # 精确计算所有 4^3 = 64 条长度为 3 的目标序列真实概率（起始状态固定为 0）
    exact_probs: dict[tuple[int, ...], float] = {}
    for a in range(4):
        for b in range(4):
            for c in range(4):
                exact_probs[(a, b, c)] = (
                    target_trans[0][a] * target_trans[a][b] * target_trans[b][c]
                )

    emp_counts: dict[tuple[int, ...], int] = {k: 0 for k in exact_probs}
    total_rounds = 0
    total_emitted = 0

    for _ in range(trials):
        generated: list[int] = []
        cur_state = 0
        while len(generated) < seq_len:
            d_tokens: list[int] = []
            d_probs: list[list[float]] = []
            tmp_state = cur_state
            for _ in range(gamma):
                q = draft_trans[tmp_state]
                tok = sample_categorical(q, rng)
                d_probs.append(q)
                d_tokens.append(tok)
                tmp_state = tok

            t_probs: list[list[float]] = [target_trans[cur_state]]
            for tok in d_tokens:
                t_probs.append(target_trans[tok])

            accepted = speculative_step(d_probs, d_tokens, t_probs, rng)
            total_rounds += 1
            total_emitted += len(accepted)
            generated.extend(accepted)
            cur_state = generated[-1]

        seq_key = tuple(generated[:seq_len])
        emp_counts[seq_key] += 1

    l1_joint = sum(
        abs(emp_counts[k] / trials - exact_probs[k]) for k in exact_probs
    )
    avg_step_tokens = total_emitted / total_rounds
    assert l1_joint < 0.025, f"多轮联合序列分布 L1 偏差过大: {l1_joint:.5f}"
    assert 2.2 < avg_step_tokens < 3.6, f"每轮平均步进词元数异常: {avg_step_tokens:.3f}"
    print(
        f"PASS 2: 多轮自回归序列联合分布一致性 (64 路径联合 L1={l1_joint:.5f}, 平均每轮产出={avg_step_tokens:.2f} 词元)"
    )


def test_speedup_inflection_points() -> None:
    """验证不同接受率下的期望加速比拐点与过长草稿回落规律。"""
    c = 0.10
    expected_opt = {
        0.5: (2, 1.46),
        0.7: (4, 1.98),
        0.8: (6, 2.47),
        0.9: (10, 3.43),
    }
    for alpha, (opt_g, opt_s) in expected_opt.items():
        table = [
            (g, expected_speedup(alpha, g, c)[1]) for g in range(1, 20)
        ]
        best_g, best_s = max(table, key=lambda item: item[1])
        assert abs(best_g - opt_g) <= 1, f"alpha={alpha} 最优草稿长度偏离: {best_g} vs {opt_g}"
        assert abs(best_s - opt_s) < 0.02, f"alpha={alpha} 最优加速比偏离: {best_s:.3f} vs {opt_s}"
        # 验证草稿步数远超拐点后加速比显著回落
        tail_s = expected_speedup(alpha, 19, c)[1]
        assert tail_s < best_s, "草稿步数越过拐点后未出现预期加速比回落"
    print("PASS 3: 期望步进词元数与草稿长度拐点公式核验通过")


def test_tree_attention_mask_and_verification() -> None:
    """验证树形注意力掩码的兄弟隔离性质以及多分支树验证相比单链的步进增益。"""
    # 6 节点候选树：0 为根(前缀末词元)，主链 0->1->2->3，分支 1->4 与 0->5
    parents = [-1, 0, 1, 2, 1, 0]
    node_tokens = [10, 21, 31, 41, 32, 22]
    mask = build_tree_mask(parents)

    # 节点 4 的祖先应仅为 {0, 1, 4}，与兄弟分支节点 2, 3, 5 严格互不可见
    assert mask[4] == [1, 1, 0, 0, 1, 0], f"节点 4 掩码错误: {mask[4]}"
    assert mask[3] == [1, 1, 1, 1, 0, 0], f"节点 3 掩码错误: {mask[3]}"
    assert mask[5] == [1, 0, 0, 0, 0, 1], f"节点 5 掩码错误: {mask[5]}"

    # 目标模型在根 0 预测 21（命中节点 1），在节点 1 预测 32（偏离主链节点 2，但命中次分支节点 4），在节点 4 预测 99
    target_argmax = [21, 32, 88, 77, 99, 66]
    tree_tokens, tree_path = verify_greedy_tree(parents, node_tokens, target_argmax)
    assert tree_tokens == [21, 32, 99], f"树验证产出词元错误: {tree_tokens}"
    assert tree_path == [0, 1, 4], f"树验证命中路径错误: {tree_path}"

    # 对比仅保留主链 0->1->2->3 时的单链验证：在节点 1 处即因 31 != 32 截断，仅产出 [21, 32] 共 2 个词元
    chain_parents = [-1, 0, 1, 2]
    chain_tokens, _ = verify_greedy_tree(
        chain_parents, node_tokens[:4], target_argmax[:4]
    )
    assert chain_tokens == [21, 32] and len(tree_tokens) > len(chain_tokens)
    print(
        f"PASS 4: 树形因果注意力掩码隔离性与多分支树验证增益通过 (单链产出 {len(chain_tokens)} vs 词元树产出 {len(tree_tokens)})"
    )


def test_structured_bitmask_and_constrained_speculative() -> None:
    """验证自动机预编译词表位掩码与受限投机解码回滚的 100% 语法合法性及分布无损性。"""
    # 包含多字符跨边界子词与若干非法干扰词元的词表
    vocab = [
        '{"',
        'status',
        '":"',
        'ok',
        'err',
        '","',
        'code',
        '":',
        '"',
        '200',
        '404',
        '500',
        '}',
        '{"status":"',
        '","code":',
        'null',
        'true',
        '[1,2]',
        'invalid',
    ]
    grammar = JsonStatusGrammar(vocab)

    def target_raw_logits_single(prefix: list[int]) -> list[float]:
        base = len(prefix)
        return [math.sin(0.7 * (tid + 1) + 1.3 * base) * 1.4 for tid in range(len(vocab))]

    def draft_raw_logits_single(prefix: list[int]) -> list[float]:
        base = len(prefix)
        return [math.cos(0.5 * (tid + 2) + 0.9 * base) * 1.1 for tid in range(len(vocab))]

    def target_raw_logits_batch(prefix: list[int], draft_toks: list[int]) -> list[list[float]]:
        out = [target_raw_logits_single(prefix)]
        cur = list(prefix)
        for tok in draft_toks:
            cur.append(tok)
            out.append(target_raw_logits_single(cur))
        return out

    import math

    rng = random.Random(82305)
    trials = 12_000
    auto_counts: dict[str, int] = {}
    spec_counts: dict[str, int] = {}

    # 1) 纯自回归受限解码基线
    for _ in range(trials):
        grammar.reset()
        toks: list[int] = []
        while grammar.state != grammar.ACCEPT_STATE:
            probs = softmax(
                apply_bitmask(target_raw_logits_single(toks), grammar.current_bitmask())
            )
            t = sample_categorical(probs, rng)
            toks.append(t)
            grammar.advance(t)
        text = "".join(vocab[t] for t in toks)
        parsed = json.loads(text)
        assert parsed["status"] in ("ok", "err") and parsed["code"] in (200, 404, 500)
        auto_counts[text] = auto_counts.get(text, 0) + 1

    # 2) 受限投机解码（带草稿推进与拒绝状态回滚）
    total_spec_rounds = 0
    total_spec_tokens = 0
    for _ in range(trials):
        grammar.reset()
        toks = []
        while grammar.state != grammar.ACCEPT_STATE:
            step_out = constrained_speculative_round(
                grammar,
                draft_raw_logits_single,
                target_raw_logits_batch,
                toks,
                gamma=3,
                rng=rng,
            )
            total_spec_rounds += 1
            total_spec_tokens += len(step_out)
            toks.extend(step_out)
        text = "".join(vocab[t] for t in toks)
        parsed = json.loads(text)
        assert parsed["status"] in ("ok", "err") and parsed["code"] in (200, 404, 500)
        spec_counts[text] = spec_counts.get(text, 0) + 1

    all_keys = set(auto_counts) | set(spec_counts)
    assert len(all_keys) == 6, f"合法 JSON 语义组合数应为 6 种，实测 {len(all_keys)}"
    l1_diff = sum(
        abs(auto_counts.get(k, 0) / trials - spec_counts.get(k, 0) / trials)
        for k in all_keys
    )
    assert l1_diff < 0.025, f"受限投机解码与受限自回归分布偏差过大: L1={l1_diff:.5f}"
    avg_yield = total_spec_tokens / total_spec_rounds
    print(
        f"PASS 5: 结构化位掩码缓存与受限投机回滚验证通过 (24000 次 100% 合法 JSON, 分布 L1={l1_diff:.5f}, 平均每轮={avg_yield:.2f} 词元)"
    )


def _strip_comment(line: str) -> str:
    return re.sub(r"\s*#.*$", "", line).rstrip()


def test_markdown_code_snippets_match() -> None:
    """校验 content.md 与 slides.md 中引用的全部 Python 代码块与 code/*.py 源文件逐行一致。"""
    code_dir = os.path.dirname(os.path.abspath(__file__))
    sub_dir = os.path.dirname(code_dir)

    py_sources: list[str] = []
    py_stripped_sources: list[str] = []
    for fname in sorted(os.listdir(code_dir)):
        if fname.endswith(".py") and fname != "test.py":
            raw = open(os.path.join(code_dir, fname), encoding="utf-8").read()
            py_sources.append(raw)
            stripped_lines = [_strip_comment(ln) for ln in raw.splitlines() if _strip_comment(ln)]
            py_stripped_sources.append("\n".join(stripped_lines))

    checked_blocks = 0
    for md_name in ("content.md", "slides.md"):
        md_path = os.path.join(sub_dir, md_name)
        if not os.path.isfile(md_path):
            continue
        md_text = open(md_path, encoding="utf-8").read()
        blocks = re.findall(r"```python\n(.*?)```", md_text, flags=re.S)
        for idx, blk in enumerate(blocks, 1):
            blk_clean = blk.strip("\n")
            exact_ok = any(blk_clean in src for src in py_sources)
            blk_stripped = "\n".join(
                _strip_comment(ln) for ln in blk_clean.splitlines() if _strip_comment(ln)
            )
            stripped_ok = any(blk_stripped in s_src for s_src in py_stripped_sources)
            assert exact_ok or stripped_ok, (
                f"{md_name} 第 {idx} 个 Python 代码块未在 code/*.py 中找到逐字匹配:\n{blk_clean}"
            )
            checked_blocks += 1
    print(f"PASS 6: 正文与课件共 {checked_blocks} 处 Python 代码片段均与真实可运行源码一致")


if __name__ == "__main__":
    test_single_step_distribution_equivalence()
    test_multistep_markov_sequence_equivalence()
    test_speedup_inflection_points()
    test_tree_attention_mask_and_verification()
    test_structured_bitmask_and_constrained_speculative()
    test_markdown_code_snippets_match()
