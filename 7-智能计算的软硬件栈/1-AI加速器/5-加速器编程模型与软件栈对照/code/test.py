"""编译并测试 7.1.5 编程模型敏感度实验与正文代码一致性。"""
import glob
import os
import re
import subprocess
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
CC = ["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O2"]

subprocess.run(CC + ["-o", "prog_sim", "prog_sim.c", "-lm"], check=True)
out = subprocess.run(["./prog_sim"], capture_output=True, text=True, check=True).stdout.strip()
lines = out.splitlines()


def check_line(prefix, want):
    hit = [l for l in lines if l.startswith(prefix)]
    ok = bool(hit) and all(w in hit[0].split() for w in want.split())
    print("PASS" if ok else "FAIL", prefix, "" if ok else (hit[0] if hit else "MISSING"))
    return ok


ok = all([
    check_line("sync_pos mode=before_compute", "ok=1 cyc=7552 util=54.2"),
    check_line("sync_pos mode=after_compute", "ok=1 cyc=5248 util=78.0"),
    check_line("fusion mode=unfused", "ok=1 offB=180224 cyc=6736"),
    check_line("fusion mode=fused", "ok=1 offB=147456 cyc=5512"),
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
print("7.1.5 测试完成")
sys.exit(0 if ok else 1)
