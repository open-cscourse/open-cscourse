"""指令级并行：根据依赖关系，算出一段直线程序在无限资源下的理想并行度。"""
from asm import *
from model import decode, LAT

def schedule(prog, false_deps=False):
    """给出每条指令最早的发射周期，只考虑经过寄存器的相关。只考虑真依赖（RAW）时，寄存器相当于有无穷多个；
    false_deps 为真时，再加上 WAW 与 WAR，也就是没有寄存器重命名的情形。"""
    lat = lambda j: LAT[decode(prog[j])[0]]              # 第 j 条指令的延迟
    start, writer, readers = [], {}, {}                  # 每个寄存器最近的写者，以及写者之后的读者
    for i, w in enumerate(prog):
        kind, rd, rs1, rs2 = decode(w)
        t = 0
        for r in (rs1, rs2):                             # RAW：等产生这个值的指令算完
            if r in writer: t = max(t, start[writer[r]] + lat(writer[r]))
        if false_deps and rd:
            if rd in writer: t = max(t, start[writer[rd]] + lat(writer[rd]))    # WAW
            for j in readers.get(rd, []): t = max(t, start[j])                  # WAR
        start.append(t)
        for r in (rs1, rs2): readers.setdefault(r, []).append(i)
        if rd: writer[rd] = i; readers[rd] = []
    return start

def critical_path(prog, false_deps=False):
    s = schedule(prog, false_deps)
    return max(t + LAT[decode(w)[0]] for t, w in zip(s, prog))

def ilp(prog, false_deps=False):
    """理想的指令级并行度：指令条数除以关键路径的长度，单位是每周期多少条指令。"""
    return len(prog) / critical_path(prog, false_deps)

if __name__ == "__main__":
    from kernels import KERNEL
    print(f"{len(KERNEL)} 条指令，关键路径 {critical_path(KERNEL)} 个周期，理想 ILP {ilp(KERNEL):.2f}")
    print(f"没有寄存器重命名时，关键路径变成 {critical_path(KERNEL, True)} 个周期，ILP {ilp(KERNEL, True):.2f}")
