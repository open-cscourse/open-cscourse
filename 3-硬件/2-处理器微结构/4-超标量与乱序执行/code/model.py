"""一个与 C 模拟器相互独立的计时模型，只处理不含分支和异常的直线程序。

它只根据指令之间的相关关系和资源限制，逐周期推算每条指令的发射时刻，不看任何数据。
test.py 要求每个阶段的模拟器给出的周期数与它恰好相等。
"""
LAT = {"alu": 1, "mul": 4, "lw": 3, "sw": 1}

def decode(w):
    """把机器码变成 (种类, rd, rs1, rs2)，不用的寄存器写成 0。"""
    op, rd, rs1, rs2 = w & 0x7f, w >> 7 & 31, w >> 15 & 31, w >> 20 & 31
    if op == 0x33: return ("mul" if w >> 25 & 1 else "alu", rd, rs1, rs2)
    if op == 0x13: return ("alu", rd, rs1, 0)
    if op == 0x03: return ("lw", rd, rs1, 0)
    if op == 0x23: return ("sw", 0, rs1, rs2)
    raise ValueError("model.py 只处理直线程序")

def cycles(prog, mode, width=2, window=16, fqsize=8, robsize=32):
    """mode 取 dual、score、rename、rob、lsq 之一，返回程序全部完成所需的周期数。"""
    ins = [decode(w) for w in prog]
    n = len(ins)
    fq, win = [], []                    # 取指队列与窗口（发射队列），元素是指令编号
    issue = [None] * n                  # 每条指令的发射周期
    commit = [None] * n                 # 每条指令的提交周期（rob 与 lsq）
    ready_at = {}                       # dual、score：每个逻辑寄存器的值可用的周期
    last = {}                           # rename 及以后：每个逻辑寄存器最近一次被谁写
    prod = [None] * n                   # rename 及以后：两个源操作数分别由谁产生
    nfetch = ndisp = ncommit = 0
    done = lambda i: issue[i] + LAT[ins[i][0]] + 1     # 写回周期

    for t in range(1, 10000):
        if mode in ("rob", "lsq"):                      # 提交
            k = 0
            while k < width and ncommit < ndisp and issue[ncommit] is not None and done(ncommit) < t:
                commit[ncommit] = t; ncommit += 1; k += 1
        # 发射
        nmem = nmul = k = 0
        i = 0
        while i < len(win) and k < width:
            c = win[i]; kind, rd, rs1, rs2 = ins[c]
            older = win[:i]                             # 窗口里更老、还没有发射的指令
            if mode == "dual":
                ok = i == 0 and all(ready_at.get(r, 0) <= t for r in (rs1, rs2, rd))
            elif mode == "score":
                ok = all(ready_at.get(r, 0) <= t for r in (rs1, rs2, rd)) and not any(
                    (ins[o][1] and (ins[o][1] in (rs1, rs2) or ins[o][1] == rd))
                    or (rd and rd in (ins[o][2], ins[o][3]))
                    or (kind in ("lw", "sw") and ins[o][0] in ("lw", "sw")) for o in older)
            else:
                ok = all(p is None or (issue[p] is not None and issue[p] + LAT[ins[p][0]] <= t) for p in prod[c])
                if mode == "rename":
                    ok = ok and not (kind in ("lw", "sw") and any(ins[o][0] in ("lw", "sw") for o in older))
                if kind == "lw" and mode == "rob":      # 更老的 sw 必须已经提交
                    ok = ok and all(not (ins[o][0] == "sw" and (commit[o] is None or commit[o] > t)) for o in range(c))
                if kind == "lw" and mode == "lsq":      # 更老的 sw 必须已经算出地址
                    ok = ok and all(ins[o][0] != "sw" or (issue[o] is not None and issue[o] < t) for o in range(c))
            if ok and kind in ("lw", "sw") and nmem: ok = False
            if ok and kind == "mul" and nmul: ok = False
            if not ok: i += 1; continue
            nmem += kind in ("lw", "sw"); nmul += kind == "mul"
            issue[c] = t
            if rd and mode in ("dual", "score"): ready_at[rd] = t + LAT[kind]
            win.pop(i); k += 1
        # 译码或重命名
        for _ in range(width):
            if not fq or len(win) >= window: break
            if mode in ("rob", "lsq") and ndisp - ncommit >= robsize: break
            c = fq.pop(0)
            prod[c] = (last.get(ins[c][2]), last.get(ins[c][3]))
            if ins[c][1]: last[ins[c][1]] = c
            win.append(c); ndisp += 1
        # 取指
        for _ in range(width):
            if nfetch < n and len(fq) < fqsize: fq.append(nfetch); nfetch += 1
        if mode in ("rob", "lsq"):
            if ncommit == n: return t
        elif nfetch == n and not fq and not win and all(issue[i] is not None and done(i) <= t for i in range(n)):
            return t
