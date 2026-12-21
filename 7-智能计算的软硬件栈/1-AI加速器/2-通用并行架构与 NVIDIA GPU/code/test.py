"""编译并测试 7.1.2 GPU 微架构模型与正文代码一致性。"""
import glob
import os
import re
import subprocess
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
CC = ["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O2"]

subprocess.run(CC + ["-o", "gpu_sim", "gpu_sim.c", "-lm"], check=True)
out = subprocess.run(["./gpu_sim"], capture_output=True, text=True, check=True).stdout.strip()
lines = out.splitlines()


def check_line(prefix, want):
    hit = [l for l in lines if l.startswith(prefix)]
    ok = bool(hit) and all(w in hit[0].split() for w in want.split())
    print("PASS" if ok else "FAIL", prefix, "" if ok else (hit[0] if hit else "MISSING"))
    return ok


ok = all([
    check_line("warp_hide W=1 ", "cyc=13880 util=9.2"),
    check_line("warp_hide W=8 ", "cyc=14020 util=73.0"),
    check_line("warp_hide W=12 ", "cyc=15360 util=100.0"),
    check_line("div mode=warp_aligned", "cyc=768 simd_util=100.0"),
    check_line("div mode=lane_divergent", "cyc=1280 simd_util=60.0"),
    check_line("coalesce stride=1 ", "txns=1 eff=100.0"),
    check_line("coalesce stride=32 ", "txns=32 eff=3.1"),
    check_line("bank ldm=32 ", "ways=32"),
    check_line("bank ldm=33 ", "ways=1"),
    check_line("tc_pipe mode=sync", "ok=1 cyc=8704 tc_busy=4096 tc_util=47.1"),
    check_line("tc_pipe mode=async_2stage", "ok=1 cyc=5632 tc_busy=4096 tc_util=72.7"),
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
print("7.1.2 测试完成")
sys.exit(0 if ok else 1)
