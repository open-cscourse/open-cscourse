"""编译并测试 7.1.3 Google TPU 脉动阵列模型与正文代码一致性。"""
import glob
import os
import re
import subprocess
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
CC = ["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O2"]

subprocess.run(CC + ["-o", "tpu_sim", "tpu_sim.c", "-lm"], check=True)
out = subprocess.run(["./tpu_sim"], capture_output=True, text=True, check=True).stdout.strip()
lines = out.splitlines()


def check_line(prefix, want):
    hit = [l for l in lines if l.startswith(prefix)]
    ok = bool(hit) and all(w in hit[0].split() for w in want.split())
    print("PASS" if ok else "FAIL", prefix, "" if ok else (hit[0] if hit else "MISSING"))
    return ok


ok = all([
    check_line("mxu_slice S=16 ", "ok=1 cyc=6016 shape=100.0 stream=68.1 util=68.1"),
    check_line("mxu_slice S=128 ", "ok=1 cyc=318 shape=100.0 stream=20.1 mac_per_cyc=3297.4"),
    check_line("mxu_slice S=256 ", "ok=1 cyc=574 shape=25.0 stream=11.1 util=2.8 mac_per_cyc=1826.8"),
    check_line("scale case=narrow_64 S=128", "util=5.0"),
    check_line("scale case=narrow_64 S=256", "util=0.7"),
    check_line("scale case=prefill_2048 S=128", "util=89.0"),
    check_line("scale case=prefill_2048 S=256", "util=80.1"),
    check_line("tpu_v1 ", "tops=91.8 ridge_mac=1349 accum_mib=4"),
    check_line("tpu_v4 ", "ridge_flop=229.2 ridge_mac=114.6 shift_x=11.8"),
    check_line("static_pipe ", "base=2048 stall=2248 slow_pct=9.8"),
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
print("7.1.3 测试完成")
sys.exit(0 if ok else 1)
