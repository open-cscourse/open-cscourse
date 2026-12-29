#!/usr/bin/env python3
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

import backend_sim as bs  # noqa: E402
import ir_optimizer as iro  # noqa: E402


def strip_trailing_comment(line: str, lang: str) -> str:
    if lang in {"python", "py"}:
        line = re.sub(r"\s+#.*$", "", line)
    elif lang in {"c", "cpp"}:
        line = re.sub(r"\s+//.*$", "", line)
    return line.rstrip()


def normalize_block(text: str, lang: str, strip_comments: bool = False) -> str:
    lines = text.strip("\n").splitlines()
    if strip_comments:
        lines = [strip_trailing_comment(ln, lang) for ln in lines]
    else:
        lines = [ln.rstrip() for ln in lines]
    return "\n".join(lines).strip()


def test_ir_optimizer_passes() -> None:
    pre, body = iro.build_stencil_cfg()
    iters = 100
    c0 = iro.estimate_cycles(pre, body, iters)
    pre1 = iro.fold_and_reduce(pre)
    body1 = iro.fold_and_reduce(pre1 + body)[len(pre1):]
    c1 = iro.estimate_cycles(pre1, body1, iters)
    body2 = iro.eliminate_cse(body1)
    c2 = iro.estimate_cycles(pre1, body2, iters)
    pre3, body3 = iro.hoist_licm(pre1, body2)
    c3 = iro.estimate_cycles(pre3, body3, iters)
    pre4, body4 = iro.eliminate_dce(pre3, body3, set())
    c4 = iro.estimate_cycles(pre4, body4, iters)

    assert (c0, c1, c2, c3, c4) == (4001, 3601, 3001, 2308, 2306), (c0, c1, c2, c3, c4)

    for row in (1, 2, 3):
        for scale in (1, 5, 9):
            env = {"row": row, "n": 110, "scale": scale}
            src = [(i * 7 + 3) % 97 for i in range(600)]
            mem_base, trace_base = iro.execute_cfg(pre, body, env, src, iters)
            mem_opt, trace_opt = iro.execute_cfg(pre4, body4, env, src, iters)
            assert mem_base == mem_opt
            assert trace_base == trace_opt

    print("PASS ir_optimizer: equivalence and cycle cascade 4001 -> 3601 -> 3001 -> 2308 -> 2306")


def test_observable_behavior_guards() -> None:
    pre = [iro.Inst("k", "mov", 4, 0)]
    body = [
        iro.Inst("col", "phi", 1, "col_next"),
        iro.Inst("inv", "add", "k", 10),
        iro.Inst("unused_ext", "call", "audit_hook", 42),
        iro.Inst("unused_vol", "load_vol", 0, 0),
        iro.Inst("col_next", "add", "col", 1),
    ]
    env = {}
    src = [99]
    _, trace0 = iro.execute_cfg(pre, body, env, src, 8)
    pre_h, body_h = iro.hoist_licm(pre, body)
    pre_d, body_d = iro.eliminate_dce(pre_h, body_h, set())
    _, trace1 = iro.execute_cfg(pre_d, body_d, env, src, 8)

    body_ops = [ins.op for ins in body_d]
    assert "call" in body_ops and "load_vol" in body_ops
    assert all(ins.dst != "inv" for ins in pre_d + body_d)
    assert trace0 == trace1 and len(trace1) == 16
    print("PASS ir_optimizer: observable side effects (call and volatile load) preserved")


def test_backend_isel_regalloc_sched() -> None:
    tree = bs.Expr("add", (
        bs.Expr("load", (
            bs.Expr("add", (
                bs.Expr("reg", (), "base"),
                bs.Expr("shl", (bs.Expr("reg", (), "idx"), bs.Expr("const", (), "2"))),
            )),
        )),
        bs.Expr("mul", (bs.Expr("reg", (), "a"), bs.Expr("reg", (), "b"))),
    ))
    naive_cost, naive_insts = bs.select_tile(tree, allow_complex=False)
    opt_cost, opt_insts = bs.select_tile(tree, allow_complex=True)
    assert (naive_cost, len(naive_insts)) == (10, 5)
    assert (opt_cost, len(opt_insts)) == (7, 2)
    print("PASS backend_sim: tree pattern instruction selection 10 cycles/5 insts -> 7 cycles/2 insts")

    vcode = [
        bs.VInst("v_cold", ("arg0",)),
        bs.VInst("v0", ("arg1",)),
        bs.VInst("v1", ("v0",)),
        bs.VInst("v2", ("v0", "v1")),
        bs.VInst("res", ("v0", "v1", "v2", "v_cold")),
    ]
    adj = bs.build_interference(vcode, {"res"})
    weights = {"arg0": 2, "arg1": 2, "v_cold": 1, "v0": 10, "v1": 10, "v2": 10, "res": 5}
    asgn3 = bs.allocate_registers(adj, weights, k=3)
    assert asgn3["v_cold"] == "SPILLED"
    assert all(asgn3[v].startswith("r") for v in ("v0", "v1", "v2"))
    for u, nbrs in adj.items():
        if asgn3[u] != "SPILLED":
            for w in nbrs:
                if asgn3[w] != "SPILLED":
                    assert asgn3[u] != asgn3[w], f"collision {u} and {w}"

    asgn4 = bs.allocate_registers(adj, weights, k=4)
    assert "SPILLED" not in asgn4.values()
    print("PASS backend_sim: Chaitin graph-coloring register allocation and spill selection")

    bb = [
        bs.SchedInst(0, "ldr r1, [r_p]", "r1", ("r_p",), 3),
        bs.SchedInst(1, "add r2, r1, 1", "r2", ("r1",), 1),
        bs.SchedInst(2, "ldr r3, [r_q]", "r3", ("r_q",), 3),
        bs.SchedInst(3, "mul r4, r3, r5", "r4", ("r3", "r5"), 2),
        bs.SchedInst(4, "add r6, r2, r4", "r6", ("r2", "r4"), 1),
    ]
    in_order_span = bs.simulate_in_order(bb)
    sched, opt_span = bs.list_schedule(bb)
    assert in_order_span == 10 and opt_span == 6
    issued = {ins.idx: cyc for cyc, ins in sched}
    assert issued[2] + 3 <= issued[3]
    assert issued[0] + 3 <= issued[1]
    assert issued[3] + 2 <= issued[4] and issued[1] + 1 <= issued[4]
    print("PASS backend_sim: critical-path list scheduling 10 cycles -> 6 cycles")


def test_gcc_compilation_and_lto() -> None:
    if not shutil.which("gcc"):
        print("PASS gcc_experiments: skipped (gcc not installed)")
        return
    with tempfile.TemporaryDirectory() as tmp:
        # 1. Verify aliasing semantics & compilation of kernels.c
        driver_c = os.path.join(tmp, "driver.c")
        with open(driver_c, "w", encoding="utf-8") as f:
            f.write(
                "#include <assert.h>\n"
                "void twiddle_alias(int *xp, int *yp);\n"
                "void twiddle_restrict(int * restrict xp, const int * restrict yp);\n"
                "int stable_accum(const int *arr, int n);\n"
                "int main(void) {\n"
                "    int x = 5; twiddle_alias(&x, &x); assert(x == 20);\n"
                "    int a = 5, b = 5; twiddle_restrict(&a, &b); assert(a == 15);\n"
                "    int arr[3] = {2, 4, 6}; assert(stable_accum(arr, 3) == 12);\n"
                "    return 0;\n"
                "}\n"
            )
        bin_k = os.path.join(tmp, "kernels_bin")
        subprocess.check_call([
            "gcc", "-std=c99", "-O2", "-Wall", "-Werror",
            os.path.join(HERE, "kernels.c"), driver_c, "-o", bin_k,
        ])
        subprocess.check_call([bin_k])

        # 2. Verify separate -O2 vs -O2 -flto cross-translation-unit inlining
        sep_bin = os.path.join(tmp, "sep_bin")
        lto_bin = os.path.join(tmp, "lto_bin")
        subprocess.check_call(["gcc", "-O2", "-c", os.path.join(HERE, "lto_callee.c"), "-o", f"{tmp}/c1.o"])
        subprocess.check_call(["gcc", "-O2", "-c", os.path.join(HERE, "lto_caller.c"), "-o", f"{tmp}/c2.o"])
        subprocess.check_call(["gcc", "-O2", f"{tmp}/c1.o", f"{tmp}/c2.o", "-o", sep_bin])
        subprocess.check_call([sep_bin])

        subprocess.check_call(["gcc", "-O2", "-flto", "-c", os.path.join(HERE, "lto_callee.c"), "-o", f"{tmp}/l1.o"])
        subprocess.check_call(["gcc", "-O2", "-flto", "-c", os.path.join(HERE, "lto_caller.c"), "-o", f"{tmp}/l2.o"])
        subprocess.check_call(["gcc", "-O2", "-flto", f"{tmp}/l1.o", f"{tmp}/l2.o", "-o", lto_bin])
        subprocess.check_call([lto_bin])

        if shutil.which("nm"):
            nm_sep = subprocess.check_output(["nm", sep_bin], text=True)
            nm_lto = subprocess.check_output(["nm", lto_bin], text=True)
            assert "clamp_and_scale" in nm_sep
            assert "clamp_and_scale" not in nm_lto

    print("PASS gcc_experiments: aliasing semantics, pragma compile, and cross-file LTO inlining verified")


def test_markdown_code_snippets_match() -> None:
    sources = {}
    for fname in os.listdir(HERE):
        if fname.endswith((".c", ".py")) and fname != "test.py":
            raw = open(os.path.join(HERE, fname), encoding="utf-8").read()
            lang = "c" if fname.endswith(".c") else "python"
            sources[fname] = (
                lang,
                normalize_block(raw, lang, strip_comments=False),
                normalize_block(raw, lang, strip_comments=True),
            )

    fence_re = re.compile(r"```([a-zA-Z0-9_+-]*)\n(.*?)```", re.S)
    checked = 0
    for md_name in ("content.md", "slides.md"):
        md_path = os.path.join(SUB_DIR, md_name)
        md_text = open(md_path, encoding="utf-8").read()
        for lang, block in fence_re.findall(md_text):
            norm_exact = normalize_block(block, lang, strip_comments=False)
            norm_nocom = normalize_block(block, lang, strip_comments=True)
            matched = any(
                norm_exact in src_exact or norm_nocom in src_nocom
                for _, (_, src_exact, src_nocom) in sources.items()
            )
            assert matched, f"Unmatched code snippet in {md_name}:\n{block}"
            checked += 1

    assert checked >= 8, f"Expected >= 8 checked snippets, got {checked}"
    print(f"PASS doc_snippets: all {checked} fenced code blocks in content.md and slides.md match code/ verbatim")


if __name__ == "__main__":
    test_ir_optimizer_passes()
    test_observable_behavior_guards()
    test_backend_isel_regalloc_sched()
    test_gcc_compilation_and_lto()
    test_markdown_code_snippets_match()
    shutil.rmtree(os.path.join(HERE, "__pycache__"), ignore_errors=True)
