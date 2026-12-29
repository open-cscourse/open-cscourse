#!/usr/bin/env python3
"""2.4.2 中间表示与 LLVM 自检测试脚本。"""

import os
import re
import shutil
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True

HERE = os.path.dirname(os.path.abspath(__file__))
SUB_DIR = os.path.dirname(HERE)
sys.path.insert(0, HERE)

import mini_ir  # noqa: E402
import ll_interp  # noqa: E402


def cleanup_pycache() -> None:
    p = os.path.join(HERE, "__pycache__")
    if os.path.isdir(p):
        shutil.rmtree(p, ignore_errors=True)


def strip_line_comment(line: str) -> str:
    for sep in ("#", "//", ";"):
        if sep in line:
            line = line.split(sep, 1)[0]
    return line.rstrip()


def block_matches_any_source(snippet: str, sources: list[str]) -> bool:
    norm_snip = "\n".join(ln.rstrip() for ln in snippet.strip().splitlines())
    if not norm_snip:
        return True
    for src in sources:
        norm_src = "\n".join(ln.rstrip() for ln in src.splitlines())
        if norm_snip in norm_src:
            return True
    # 退一步：去行尾注释后再做连续子串匹配
    bare_snip = "\n".join(
        strip_line_comment(ln) for ln in snippet.strip().splitlines() if strip_line_comment(ln).strip()
    )
    for src in sources:
        bare_src = "\n".join(
            strip_line_comment(ln) for ln in src.splitlines() if strip_line_comment(ln).strip()
        )
        if bare_snip and bare_snip in bare_src:
            return True
    return False


def extract_fenced_blocks(md_text: str) -> list[tuple[str, str]]:
    blocks: list[tuple[str, str]] = []
    in_fence = False
    lang = ""
    buf: list[str] = []
    for line in md_text.splitlines():
        m = re.match(r"^\s*```([\w+-]*)\s*$", line)
        if m and not in_fence:
            in_fence = True
            lang = m.group(1)
            buf = []
            continue
        if in_fence and re.match(r"^\s*```\s*$", line):
            in_fence = False
            blocks.append((lang, "\n".join(buf)))
            continue
        if in_fence:
            buf.append(line)
    return blocks


def main() -> int:
    cases = [0, 1, 3, 4, 6, 10]
    expected = {0: 0, 1: 10, 3: 30, 4: 40, 6: 42, 10: 46}

    # 1. C 参考实现与 gcc 真机对照
    c_path = os.path.join(HERE, "sum_step.c")
    with tempfile.TemporaryDirectory() as tmpd:
        exe = os.path.join(tmpd, "sum_step_bin")
        subprocess.run(["gcc", "-O2", c_path, "-o", exe], check=True)
        out = subprocess.check_output([exe], text=True).strip().splitlines()
        c_res = {int(k): int(v) for k, v in (ln.split(":") for ln in out)}
    assert c_res == expected, f"C output mismatch: {c_res}"
    print(f"PASS 1. C 基准与 gcc 执行验证通过: {c_res}")

    # 2. 三地址码切分与控制流图构建
    tac_fn = mini_ir.slice_basic_blocks("sum_step", ["n"], mini_ir.SUM_STEP_TAC)
    assert len(tac_fn.blocks) == 7
    edge_cnt = sum(len(b.succs) for b in tac_fn.blocks)
    assert edge_cnt == 8
    assert tac_fn.instr_count() == 18
    for n in cases:
        val, _ = mini_ir.interp_ir(tac_fn, {"n": n})
        assert val == expected[n]
    _, tac_steps_10 = mini_ir.interp_ir(tac_fn, {"n": 10})
    print(
        f"PASS 2. 三地址码切分与 CFG 构建通过: {len(tac_fn.blocks)} 个基本块, "
        f"{edge_cnt} 条有向边, {tac_fn.instr_count()} 条静态指令 (n=10 动态 {tac_steps_10} 步)"
    )

    # 3. 支配树、支配边界与 SSA 构造
    idom = mini_ir.compute_idom(tac_fn)
    assert idom["entry"] is None
    assert idom["loop_cond"] == "entry"
    assert idom["if_merge"] == "loop_body"
    df = mini_ir.compute_dominance_frontier(tac_fn, idom)
    assert df["then_blk"] == {"if_merge"}
    assert df["else_blk"] == {"if_merge"}
    assert df["if_merge"] == {"loop_cond"}

    ssa_fn = mini_ir.convert_to_ssa(tac_fn)
    phis = [
        (b.label, inst.dest)
        for b in ssa_fn.blocks
        for inst in b.instrs
        if inst.op == "phi"
    ]
    assert len(phis) == 3, f"Expected 3 phi nodes, got {phis}"
    all_defs = [
        inst.dest
        for b in ssa_fn.blocks
        for inst in b.instrs
        if inst.dest is not None
    ]
    assert len(all_defs) == len(set(all_defs)), "SSA 单一赋值性质被破坏"
    for n in cases:
        val, _ = mini_ir.interp_ir(ssa_fn, {"n": n})
        assert val == expected[n]
    _, ssa_steps_10 = mini_ir.interp_ir(ssa_fn, {"n": 10})
    print(
        f"PASS 3. 支配边界与 SSA 转换通过: 插入 {len(phis)} 条 phi 指令 {phis}, "
        f"共 {ssa_fn.instr_count()} 条静态指令 (n=10 动态 {ssa_steps_10} 步)"
    )

    # 4. SSA 两遍优化流水线（常量传播 + 死代码消除）与分析缓存验证
    opt_fn = mini_ir.convert_to_ssa(tac_fn)
    am = mini_ir.AnalysisManager()
    _ = am.get_idom(opt_fn)
    pm = mini_ir.PassManager(
        [mini_ir.ConstantPropagationPass(), mini_ir.DeadCodeEliminationPass()]
    )
    pm.run(opt_fn, am)
    assert "idom" in am._cache, "idom 分析缓存应当被保留"
    assert opt_fn.instr_count() == 15, f"Expected 15 instrs, got {opt_fn.instr_count()}"
    assert len(opt_fn.block_map()["entry"].instrs) == 1
    for n in cases:
        val, _ = mini_ir.interp_ir(opt_fn, {"n": n})
        assert val == expected[n]
    _, opt_steps_10 = mini_ir.interp_ir(opt_fn, {"n": 10})
    print(
        f"PASS 4. SSA 常量传播与死代码消除通过: 静态指令 {ssa_fn.instr_count()} -> "
        f"{opt_fn.instr_count()} 条, entry 块收敛为 1 条跳转 (n=10 动态 {opt_steps_10} 步)"
    )

    # 5. LLVM IR (.ll) 四级容器、Value-Use 链与 mem2reg 前后执行对比
    mem_mod = ll_interp.parse_ll_module(
        open(os.path.join(HERE, "sum_step_mem.ll"), encoding="utf-8").read(),
        "sum_step_mem.ll",
    )
    ssa_mod = ll_interp.parse_ll_module(
        open(os.path.join(HERE, "sum_step_ssa.ll"), encoding="utf-8").read(),
        "sum_step_ssa.ll",
    )
    opt_mod = ll_interp.parse_ll_module(
        open(os.path.join(HERE, "sum_step_opt.ll"), encoding="utf-8").read(),
        "sum_step_opt.ll",
    )
    mem_fn = mem_mod.functions[0]
    ll_ssa_fn = ssa_mod.functions[0]
    ll_opt_fn = opt_mod.functions[0]

    for n in cases:
        v1, _ = ll_interp.exec_ll_function(mem_fn, [n])
        v2, _ = ll_interp.exec_ll_function(ll_ssa_fn, [n])
        v3, _ = ll_interp.exec_ll_function(ll_opt_fn, [n])
        assert v1 == v2 == v3 == expected[n]

    _, st_mem = ll_interp.exec_ll_function(mem_fn, [10])
    _, st_ssa = ll_interp.exec_ll_function(ll_ssa_fn, [10])
    _, st_opt = ll_interp.exec_ll_function(ll_opt_fn, [10])
    assert st_mem["mem"] > 0 and st_ssa["mem"] == 0 and st_opt["mem"] == 0

    # 若本机装有 llvm-as / opt 则额外执行原生工具链语法校验
    llvm_as = shutil.which("llvm-as")
    if llvm_as:
        for fn_ll in ("sum_step_mem.ll", "sum_step_ssa.ll", "sum_step_opt.ll"):
            subprocess.run(
                [llvm_as, os.path.join(HERE, fn_ll), "-o", os.devnull], check=True
            )

    print(
        f"PASS 5. LLVM IR 四级模型与 mem2reg 验证通过: 静态指令 "
        f"{mem_fn.instr_count()}(栈槽) -> {ll_ssa_fn.instr_count()}(SSA) -> "
        f"{ll_opt_fn.instr_count()}(优化); n=10 动态指令 "
        f"{st_mem['total']}(访存 {st_mem['mem']} 次) -> {st_ssa['total']} -> {st_opt['total']}"
    )

    # 6. 校验 content.md 与 slides.md 中的全部代码片段与 code/ 源文件一致
    code_sources = []
    for fname in sorted(os.listdir(HERE)):
        fpath = os.path.join(HERE, fname)
        if os.path.isfile(fpath) and fname.endswith((".c", ".py", ".ll", ".sh")):
            code_sources.append(open(fpath, encoding="utf-8").read())

    checked_blocks = 0
    for doc_name in ("content.md", "slides.md"):
        doc_path = os.path.join(SUB_DIR, doc_name)
        if not os.path.isfile(doc_path):
            continue
        blocks = extract_fenced_blocks(open(doc_path, encoding="utf-8").read())
        for idx, (lang, snippet) in enumerate(blocks, 1):
            if not block_matches_any_source(snippet, code_sources):
                first_ln = snippet.strip().splitlines()[0] if snippet.strip() else ""
                print(
                    f"FAIL 6. {doc_name} 第 {idx} 个代码块 ({lang}) 未在 code/ 中找到逐字匹配: {first_ln}"
                )
                return 1
            checked_blocks += 1

    print(f"PASS 6. 正文与幻灯片共 {checked_blocks} 处代码块与 code/ 源文件逐字一致")
    return 0


if __name__ == "__main__":
    try:
        rc = main()
    finally:
        cleanup_pycache()
    sys.exit(rc)
