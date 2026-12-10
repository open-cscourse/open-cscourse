"""运行 code/ 下的模拟器，把逐周期的流水线视图转成 JSON，供 trace.typ 画图。
用法：python3 gen_trace.py（需要先在 code/ 下编译出各阶段的可执行文件）。"""
import json, subprocess, sys, os
here = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(here, "..", "code"))
from kernels import *

def trace(exe, prog, data=None):
    args = [os.path.join(here, "..", "code", exe), "-t", *[f"m{a}={v}" for a, v in (data or {}).items()],
            *[f"{i & 0xffffffff:08x}" for i in prog]]
    lines = subprocess.run(args, capture_output=True, text=True, check=True).stdout.rstrip("\n").split("\n")
    n = int(lines[-1].split("cycles=")[1])
    rows = []
    for l in lines[2:-1]:                      # 前两行是周期的刻度，最后一行是结果
        rows.append([l[:22].strip(), l[22:22 + n]])
    return {"cycles": n, "rows": rows}

jobs = {"dual": ("dual", KERNEL, KERNEL_DATA), "score": ("score", KERNEL, KERNEL_DATA),
        "rename": ("rename", KERNEL, KERNEL_DATA), "rob": ("rob", KERNEL, KERNEL_DATA),
        "exc": ("exc", TRAP_SKIP, None), "forward-rob": ("rob", FORWARD, FORWARD_DATA),
        "forward-lsq": ("lsq", FORWARD, FORWARD_DATA), "branchy-rob": ("rob", BRANCHY, BRANCHY_DATA),
        "branchy-ckpt": ("ckpt", BRANCHY, BRANCHY_DATA)}
for name, (exe, prog, data) in jobs.items():
    t = trace(exe, prog, data)
    if name.startswith("branchy"):             # 只保留前两轮循环里出现预测错误的部分
        t["rows"] = t["rows"][:19]
    json.dump(t, open(os.path.join(here, f"trace-{name}.json"), "w"), ensure_ascii=False)
    print(name, t["cycles"], len(t["rows"]))
