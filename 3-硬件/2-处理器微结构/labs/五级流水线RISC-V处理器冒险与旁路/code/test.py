"""Verification suite for the 5-stage RV32I pipelined processor simulator.

Tests:
  1. Architectural equivalence (regs + dmem + retired count) vs golden single-cycle ISA
     across all 3 realistic workloads and all 4 progressive pipeline configs (12 runs).
  2. Exact 5-stage cycle conservation law (cycles == retired + stalls + flushes + 4).
  3. Forwarding priority (EX/MEM overrides MEM/WB), x0 zero-hardwiring, SUB & SW rs2 fwd.
  4. Load-use 1-cycle interlock vs conservative stall & instruction scheduling elimination.
  5. 2-bit saturating BHT hysteresis on periodic outlier branch + JAL link register.
  6. Progressive CPI speedup & exact quantitative benchmark metrics.
  7. Verbatim code consistency between pipeline_sim.py and content.md / slides.md.
"""

from __future__ import annotations

import pathlib
import re
import sys

from pipeline_sim import (
    ALL_CONFIGS,
    CONFIG_ALU_FORWARD,
    CONFIG_BHT_2BIT,
    CONFIG_LOAD_USE_INTERLOCK,
    CONFIG_STALL_ONLY,
    WORKLOADS,
    FiveStagePipeline,
    assemble,
    build_array_sum_workload,
    build_branch_filter_workload,
    build_load_use_chain_workload,
    run_benchmark_suite,
    run_single_cycle_ref,
)


def test_architectural_equivalence() -> None:
    """All 4 pipeline configs must match single-cycle golden ISA bit-for-bit."""
    for wl_name, builder in WORKLOADS.items():
        prog, init_mem = builder()
        golden = run_single_cycle_ref(prog, init_mem=init_mem)
        for cfg in ALL_CONFIGS:
            res = FiveStagePipeline(prog, cfg, init_mem=init_mem).run()
            assert res.state.regs == golden.regs, (
                f"regs mismatch on {wl_name}/{cfg.name}"
            )
            assert res.state.dmem == golden.dmem, (
                f"dmem mismatch on {wl_name}/{cfg.name}"
            )
            assert res.state.instructions == golden.instructions, (
                f"retired count mismatch on {wl_name}/{cfg.name}"
            )
    print("PASS test_architectural_equivalence (3 workloads x 4 configs = 12 runs)")


def test_cycle_conservation_law() -> None:
    """Verify exact 5-stage pipeline accounting: cycles = retired + stalls + flushes + 4."""
    suite = run_benchmark_suite()
    for wl_name, cfg_map in suite.items():
        for cfg_name, m in cfg_map.items():
            expected = m.retired + m.data_stall_cycles + m.flush_bubbles + 4
            assert m.cycles == expected, (
                f"cycle conservation failed on {wl_name}/{cfg_name}: "
                f"actual={m.cycles} expected={expected}"
            )
    print("PASS test_cycle_conservation_law (all 12 runs exact)")


def test_forwarding_priority_x0_and_store_data() -> None:
    """EX/MEM must take precedence over MEM/WB; x0 never forwards; SW rs2 forwards."""
    src = """
        ADDI x1, x0, 10
        ADDI x1, x0, 25
        ADD  x2, x1, x1
        SUB  x3, x2, x1
        ADDI x0, x0, 99
        ADD  x4, x0, x3
        SW   x4, 16(x0)
        LW   x5, 16(x0)
    """
    prog = assemble(src)
    golden = run_single_cycle_ref(prog)
    assert golden.regs[0] == 0
    assert golden.regs[2] == 50  # 25 + 25 (newest x1!)
    assert golden.regs[3] == 25  # 50 - 25
    assert golden.regs[4] == 25  # x0 stayed 0
    assert golden.regs[5] == 25  # SW forwarded x4 correctly
    assert golden.dmem[16] == 25

    for cfg in ALL_CONFIGS:
        res = FiveStagePipeline(prog, cfg).run()
        assert res.state.regs == golden.regs, f"regs mismatch on {cfg.name}"
        assert res.state.dmem == golden.dmem, f"dmem mismatch on {cfg.name}"

    res_fwd = FiveStagePipeline(prog, CONFIG_LOAD_USE_INTERLOCK).run()
    assert res_fwd.metrics.data_stall_cycles == 0
    assert res_fwd.metrics.fwd_ex_to_ex >= 4
    print("PASS test_forwarding_priority_x0_and_store_data (EX/MEM priority, x0, SUB, SW)")


def test_load_use_interlock_and_scheduling() -> None:
    """Distance-1 load-use costs 1 bubble in Config 3; distance-2 costs 0 bubbles."""
    src_d1 = """
        LW   x1, 0(x0)
        ADD  x2, x1, x1
    """
    src_d2 = """
        LW   x1, 0(x0)
        ADDI x3, x0, 7
        ADD  x2, x1, x3
    """
    mem = {0: 42}

    p1 = assemble(src_d1)
    r1_m1 = FiveStagePipeline(p1, CONFIG_STALL_ONLY, init_mem=mem).run()
    r1_m2 = FiveStagePipeline(p1, CONFIG_ALU_FORWARD, init_mem=mem).run()
    r1_m3 = FiveStagePipeline(p1, CONFIG_LOAD_USE_INTERLOCK, init_mem=mem, record_trace=True).run()
    assert r1_m1.metrics.data_stall_cycles == 2
    assert r1_m2.metrics.data_stall_cycles == 2
    assert r1_m3.metrics.data_stall_cycles == 1
    assert r1_m3.metrics.fwd_mem_to_ex == 2
    assert r1_m3.state.regs[2] == 84

    p2 = assemble(src_d2)
    r2_m2 = FiveStagePipeline(p2, CONFIG_ALU_FORWARD, init_mem=mem).run()
    r2_m3 = FiveStagePipeline(p2, CONFIG_LOAD_USE_INTERLOCK, init_mem=mem).run()
    assert r2_m2.metrics.data_stall_cycles == 1
    assert r2_m3.metrics.data_stall_cycles == 0
    assert r2_m3.metrics.fwd_mem_to_ex == 1
    assert r2_m3.state.regs[2] == 49
    print("PASS test_load_use_interlock_and_scheduling (d1: 2->1 stall, d2: 1->0 stall)")


def test_branch_predictor_hysteresis_and_jal_link() -> None:
    """Verify 2-bit BHT hysteresis on 87.5% taken branch and JAL link writeback."""
    prog_bf, mem_bf = build_branch_filter_workload(32)
    r_nt = FiveStagePipeline(prog_bf, CONFIG_LOAD_USE_INTERLOCK, init_mem=mem_bf).run()
    r_2b = FiveStagePipeline(prog_bf, CONFIG_BHT_2BIT, init_mem=mem_bf).run()
    assert r_nt.metrics.branch_mispredictions == 61
    assert r_2b.metrics.branch_mispredictions == 8
    assert r_2b.state.dmem[256] == 28
    assert r_2b.state.dmem[260] == 4

    # Verify JAL stores pc+4 into rd and forwards it cleanly
    prog_jal = assemble(
        """
        JAL  x1, sub
        ADDI x2, x0, 100
    sub:
        ADD  x3, x1, x0
        """
    )
    golden = run_single_cycle_ref(prog_jal)
    assert golden.regs[1] == 4
    assert golden.regs[3] == 4
    assert golden.regs[2] == 0
    for cfg in ALL_CONFIGS:
        res = FiveStagePipeline(prog_jal, cfg).run()
        assert res.state.regs == golden.regs
    print("PASS test_branch_predictor_hysteresis_and_jal_link (61->8 misp, JAL link=4)")


def test_quantitative_cpi_milestones() -> None:
    """Verify exact quantitative CPI progression and overall speedups."""
    suite = run_benchmark_suite()

    # Workload 1: array_sum — strict monotonic CPI reduction across all 4 milestones
    a = suite["array_sum"]
    assert a["1_stall_only"].cycles == 397
    assert a["2_alu_forwarding"].cycles == 333
    assert a["3_load_use_interlock"].cycles == 301
    assert a["4_bht_2bit"].cycles == 239
    assert a["1_stall_only"].cpi > a["2_alu_forwarding"].cpi > a["3_load_use_interlock"].cpi > a["4_bht_2bit"].cpi
    speedup_arr = a["1_stall_only"].cycles / a["4_bht_2bit"].cycles
    assert speedup_arr > 1.65

    # Workload 2: load_use_chain
    lu = suite["load_use_chain"]
    assert lu["1_stall_only"].cycles == 272
    assert lu["2_alu_forwarding"].cycles == 272
    assert lu["3_load_use_interlock"].cycles == 232
    assert lu["4_bht_2bit"].cycles == 194
    assert lu["3_load_use_interlock"].load_use_stalls == 40

    # Workload 3: branch_filter
    bf = suite["branch_filter"]
    assert bf["1_stall_only"].cycles == 358
    assert bf["3_load_use_interlock"].cycles == 326
    assert bf["4_bht_2bit"].cycles == 220
    assert bf["4_bht_2bit"].data_stall_cycles == 0
    assert abs(bf["4_bht_2bit"].cpi - 1.100) < 1e-6

    print(
        f"PASS test_quantitative_cpi_milestones "
        f"(array_sum {a['1_stall_only'].cpi:.3f}->{a['4_bht_2bit'].cpi:.3f}, "
        f"speedup={speedup_arr:.2f}x)"
    )


def test_doc_code_verbatim_consistency() -> None:
    """Verify Python snippets quoted in content.md and slides.md match pipeline_sim.py."""
    lab_root = pathlib.Path(__file__).resolve().parent.parent
    sim_src = (lab_root / "code" / "pipeline_sim.py").read_text(encoding="utf-8")
    norm_sim = "\n".join(line.rstrip() for line in sim_src.splitlines())

    checked = 0
    for md_name in ("content.md", "slides.md"):
        md_path = lab_root / md_name
        assert md_path.exists(), f"missing {md_name}"
        text = md_path.read_text(encoding="utf-8")
        blocks = re.findall(r"```python\n(.*?)```", text, flags=re.DOTALL)
        assert blocks, f"no python code blocks found in {md_name}"
        for idx, block in enumerate(blocks):
            snippet = "\n".join(line.rstrip() for line in block.splitlines()).strip("\n")
            if snippet.startswith("#"):
                # Allow short leading comment line before verbatim code
                lines = [l for l in snippet.splitlines() if not l.lstrip().startswith("#")]
                snippet = "\n".join(lines).strip("\n")
            # Strip common indentation to compare method bodies cleanly
            non_empty = [l for l in snippet.splitlines() if l.strip()]
            if not non_empty:
                continue
            indent = min(len(l) - len(l.lstrip()) for l in non_empty)
            dedented = "\n".join(l[indent:] if len(l) >= indent else l for l in snippet.splitlines())
            # Check either exact block or dedented block inside dedented sim lines
            found = (snippet in norm_sim) or (dedented in norm_sim)
            if not found:
                # Also allow 4-space indented method excerpts from pipeline_sim.py
                reindented = "\n".join(("    " + l) if l.strip() else "" for l in dedented.splitlines())
                found = reindented in norm_sim
            assert found, (
                f"verbatim mismatch in {md_name} python block #{idx + 1}:\n{snippet[:160]}"
            )
            checked += 1
    print(f"PASS test_doc_code_verbatim_consistency ({checked} python blocks verified)")


def main() -> int:
    test_architectural_equivalence()
    test_cycle_conservation_law()
    test_forwarding_priority_x0_and_store_data()
    test_load_use_interlock_and_scheduling()
    test_branch_predictor_hysteresis_and_jal_link()
    test_quantitative_cpi_milestones()
    test_doc_code_verbatim_consistency()
    print("ALL 7 TESTS PASSED")
    return 0


if __name__ == "__main__":
    sys.exit(main())
