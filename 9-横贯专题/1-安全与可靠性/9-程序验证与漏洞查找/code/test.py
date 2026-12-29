"""验证 9.1.9 程序验证与漏洞查找配套代码与正文及幻灯片一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import verification_fuzz_sim as vf

ok = True


def report(name: str, cond: bool, detail: str = "") -> None:
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 定长 8 位位向量二分中点规约验证（检出相加回绕溢出反例 SAT，证明差值移位公式 UNSAT）
status_bug, cex_bug = vf.verify_bv8_midpoint(use_safe_formula=False)
status_safe, cex_safe = vf.verify_bv8_midpoint(use_safe_formula=True)
loop_vcs = vf.verify_prefix_sum_loop_vcs(max_n=64)
report(
    "hoare_wp_bv8_and_loop_vcs",
    status_bug == "SAT"
    and cex_bug is not None
    and not (cex_bug["low"] <= cex_bug["mid"] <= cex_bug["high"])
    and status_safe == "UNSAT"
    and cex_safe is None
    and all(loop_vcs.values()),
    f"bug={status_bug} cex={cex_bug} safe={status_safe}",
)

# 2. DPLL 布尔可满足性求解器（区分可满足合取范式与不可满足矛盾子句集）
sat_model = vf.dpll_sat([[1, 2], [-1, 3], [-2, -3], [1, -3]])
unsat_model = vf.dpll_sat([[1, 2], [1, -2], [-1, 2], [-1, -2]])
report(
    "dpll_boolean_sat_solver",
    sat_model is not None
    and sat_model.get(1) is True
    and sat_model.get(3) is True
    and sat_model.get(2) is False
    and unsat_model is None,
    f"sat_model={sat_model} unsat={unsat_model}",
)

# 3. 双线程并发互斥协议有限状态模型检测（朴素标志协议提取最短反例迹，Peterson 协议穷举得证）
naive_mc = vf.model_check_mutex(use_peterson=False)
peterson_mc = vf.model_check_mutex(use_peterson=True)
naive_trace = naive_mc["trace"]
report(
    "concurrent_mutex_model_checking",
    naive_mc["status"] == "VIOLATION"
    and isinstance(naive_trace, list)
    and len(naive_trace) == 5
    and naive_trace[-1][0] == 2
    and naive_trace[-1][1] == 2
    and peterson_mc["status"] == "VERIFIED"
    and peterson_mc["trace"] == [],
    f"naive_trace_len={len(naive_trace)} peterson_states={peterson_mc['states']}",
)

# 4. 覆盖率引导灰盒模糊测试对比纯随机黑盒模糊测试及混合符号执行魔数破关
target_magic = b"FUZZ"
grey_res = vf.fuzz_magic_bytes(target_magic, max_steps=8000, greybox=True, seed=42)
black_res = vf.fuzz_magic_bytes(target_magic, max_steps=8000, greybox=False, seed=42)
sym_seed = vf.concolic_solve_magic32(prefix_byte0=0x7F, target_magic32=0xDEADBEEF)
report(
    "greybox_fuzzing_vs_blackbox",
    bool(grey_res["cracked"])
    and int(grey_res["steps"]) < 5000
    and (not bool(black_res["cracked"]))
    and sym_seed == b"\x7f\xef\xbe\xad\xde",
    f"grey_steps={grey_res['steps']} black_cracked={black_res['cracked']}",
)

# 5. 迷你地址消毒器 MiniASan 1/8 影子内存与中毒红区（1 字节前后越界与释放后重用即时拦截）
asan = vf.MiniASan(total_bytes=4096)
p1 = asan.malloc(13)  # 合法区间 [p1, p1 + 12]，p1 + 13 落在同 8 字节字的尾部红区 (s == 5)
ok_in_bounds = asan.check_access(p1, 13)
err_off_by_one = asan.check_access(p1 + 13, 1)
err_left_redzone = asan.check_access(p1 - 1, 1)
asan.free(p1)
err_uaf = asan.check_access(p1 + 4, 1)
report(
    "mini_asan_shadow_and_redzone",
    ok_in_bounds == "OK"
    and err_off_by_one == "HEAP_BUFFER_OVERFLOW"
    and err_left_redzone == "HEAP_BUFFER_OVERFLOW"
    and err_uaf == "USE_AFTER_FREE",
    f"in={ok_in_bounds} off1={err_off_by_one} uaf={err_uaf}",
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
