from gates import Circuit, GATES

class Net(Circuit):
    """允许有环的网表。门可以连到尚未定义的线，这样才能把输出接回输入。
    需要在环里引用的线，用 name 参数事先取好名字。"""
    def __init__(self, *inputs):
        super().__init__(*inputs)
        self.flops = []                   # 记录每个触发器：(输入线, 输出线, 它包含的门)

    def gate(self, kind, *ins, name=None):
        out = name or f"g{len(self.gates)}"
        assert out not in self.gates and out not in self.inputs, f"线 {out} 已经存在"
        self.gates[out] = (kind, list(ins))
        return out

    def nand(self, *ins, name=None): return self.gate("nand", *ins, name=name)
    def nor(self, *ins, name=None):  return self.gate("nor", *ins, name=name)

class Oscillation(Exception):
    pass

class Sim:
    """按单位延迟逐拍模拟。每一拍，每个门都根据上一拍的值算出新值，
    只有输入刚变过的门才需要重新计算。"""
    def __init__(self, net):
        self.net = net
        self.wires = self.power_on()
        self.readers = {}                 # 每根线被哪些门读取
        for out, (kind, ins) in net.gates.items():
            for w in ins: self.readers.setdefault(w, set()).add(out)
        self.dirty = set(net.gates)

    def power_on(self):
        """刚通电时环里的值是不确定的。这里取一个自洽的状态：
        求值时如果走回了正在求的线，就先把它当作 0。"""
        net, wires, busy = self.net, {w: 0 for w in self.net.inputs}, set()
        def value(w):
            if w not in wires:
                if w in busy: return 0
                busy.add(w)
                kind, ins = net.gates[w]
                wires[w] = GATES[kind](*[value(x) for x in ins])
                busy.discard(w)
            return wires[w]
        for w in net.gates: value(w)
        return wires

    def set(self, values):
        for w, v in values.items():
            if self.wires[w] != v:
                self.wires[w] = v
                self.dirty |= self.readers.get(w, set())

    def tick(self):
        """过一个时间单位，返回是否还有线在变化。"""
        new = {}
        for w in self.dirty:
            kind, ins = self.net.gates[w]
            new[w] = GATES[kind](*[self.wires[x] for x in ins])
        self.dirty = set()
        for w, v in new.items():
            if self.wires[w] != v:
                self.wires[w] = v
                self.dirty |= self.readers.get(w, set())
        return bool(self.dirty)

    def settle(self, limit=200):
        """一直走到所有的线都不再变化，返回用了多少个时间单位。"""
        for n in range(limit):
            if not self.tick(): return n
        raise Oscillation("电路在 %d 个时间单位内没有稳定" % limit)

    def watch(self, names, ticks):
        """再走 ticks 个时间单位，返回这些线在每个时刻的取值（含当前时刻）。"""
        history = {w: [self.wires[w]] for w in names}
        for _ in range(ticks):
            self.tick()
            for w in names: history[w].append(self.wires[w])
        return history
