"""编译并测试 7.1.1 定量模型与正文代码一致性。"""
import glob
import os
import re
import subprocess
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
CC = ["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O2"]

subprocess.run(CC + ["-o", "bench", "bench.c", "-lm"], check=True)
out = subprocess.run(["./bench"], capture_output=True, text=True, check=True).stdout.strip()
lines = out.splitlines()


def check_line(prefix, want):
    hit = [l for l in lines if l.startswith(prefix)]
    ok = bool(hit) and all(w in hit[0].split() for w in want.split())
    print("PASS" if ok else "FAIL", prefix, "" if ok else (hit[0] if hit else "MISSING"))
    return ok


ok = all([
    check_line("scalar_nocache", "ok=1 inst=7380992 cyc=217915392 cyc_per_mac=207.82 util=0.5 op_rd=2.000 offB=4210688 ai=0.50"),
    check_line("scalar_l1", "ok=1 inst=7380992 cyc=16106068 cyc_per_mac=15.36 util=6.5 op_rd=2.000 offB=210752 ai=9.95"),
    check_line("l1_hit_rate=99.86", "l1_hit_rate=99.86"),
    check_line("scalar_ideal", "ok=1 inst=7380992 cyc=7380992 cyc_per_mac=7.04 util=14.2 op_rd=2.000"),
    check_line("vector16", "ok=1 inst=499712 cyc=499712 cyc_per_mac=0.48 mac_per_cyc=2.10 util=13.1 op_rd=2.000"),
    check_line("matrix16", "ok=1 inst=712 cyc=4680 mac_per_cyc=224.05 util=87.5 op_rd=0.094 offB=147456 ai=14.22"),
    check_line("ridge", "a100=200.6 ascend910=213.3 tpuv4=229.2"),
    check_line("llm M=1 ", "ai=1.00 a100=0.50 ascend910=0.47 tpuv4=0.44"),
    check_line("llm M=2048 ", "ai=1024.00 a100=100.00 ascend910=100.00 tpuv4=100.00"),
    check_line("tile T=128 ", "sram_kib=64.0 ai=63.02"),
    check_line("tile T=512 ", "sram_kib=1024.0 ai=240.94"),
])

srcs = [open(f, encoding="utf-8").read() for f in glob.glob("*.c") + glob.glob("*.h")]
srcs += [re.sub(r"(\S)[ \t]+//.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md):
        continue
    for blk in re.findall(r"```c\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "代码与 code/ 不一致", blk.split("\n")[0])
print("7.1.1 测试完成")
sys.exit(0 if ok else 1)
