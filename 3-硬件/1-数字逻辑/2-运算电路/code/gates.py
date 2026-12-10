from itertools import product

# 门的类型。输入端数不限；
# 没有输入时，与非门输出 0，或非门输出 1。
GATES = {
    "nand": lambda *v: 1 - all(v),
    "nor":  lambda *v: 1 - any(v),
}

class Circuit:
    def __init__(self, *inputs):
        self.inputs = list(inputs)    # 输入线的名字
        self.gates = {}               # 网表：输出线名 -> (门的类型, 输入线名的列表)
        self.outputs = []             # 哪些线是整个电路的输出

    def gate(self, kind, *ins):
        """加入一个门，返回它的输出线的名字。
        门只能连到已经存在的线，所以电路里没有环。"""
        known = self.inputs + list(self.gates)
        assert all(w in known for w in ins)
        out = f"g{len(self.gates)}"
        self.gates[out] = (kind, list(ins))
        return out

    def nand(self, *ins): return self.gate("nand", *ins)
    def nor(self, *ins):  return self.gate("nor", *ins)

    def evaluate(self, values):
        """给定输入线的取值，算出每一根线的值。
        字典按插入顺序遍历，正好是从输入到输出的顺序。"""
        wires = dict(values)
        for out, (kind, ins) in self.gates.items():
            wires[out] = GATES[kind](*[wires[w] for w in ins])
        return wires

    def __call__(self, *bits):
        wires = self.evaluate(dict(zip(self.inputs, bits)))
        return tuple(wires[w] for w in self.outputs)

    def truth_table(self):
        """穷举全部输入组合，返回 (输入, 输出) 的列表。
        第一个输入是最高位。"""
        n = len(self.inputs)
        return [(bits, self(*bits)) for bits in product((0, 1), repeat=n)]

    def size(self):
        return len(self.gates)

def check(c, spec):
    """穷举所有输入，检查电路的输出是否与 Python 函数 spec 一致。"""
    for bits, outs in c.truth_table():
        want = tuple(spec(*bits))
        assert outs == want, f"输入 {bits}：电路输出 {outs}，应为 {want}"
