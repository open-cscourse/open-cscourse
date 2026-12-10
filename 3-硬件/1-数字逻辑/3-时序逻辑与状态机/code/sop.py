from gates import Circuit
from compose import not_

# 乘积项用字符串表示，第 i 个字符对应第 i 个输入：
# "1" 表示该输入以原变量出现，"0" 表示以反变量出现，
# "-" 表示不出现。例如 "01-" 表示（非 a）与 b，与 c 无关。

def minterms(table):
    """真值表中每个输出为 1 的行对应一个最小项，
    它包含全部输入变量。"""
    n = len(table).bit_length() - 1
    return [format(i, f"0{n}b") for i, v in enumerate(table) if v]

def build_sop(c, terms):
    """把乘积项的和实现为两级与非门，返回输出线。"""
    inverted = {}                         # 每个输入的反相只需做一次
    def literal(i, ch):
        w = c.inputs[i]
        if ch == "1": return w
        if w not in inverted: inverted[w] = not_(c, w)
        return inverted[w]
    products = []
    for t in terms:
        lits = [literal(i, ch) for i, ch in enumerate(t) if ch != "-"]
        products.append(c.nand(*lits))
    return c.nand(*products)

def from_table(names, table):
    """table[i] 是输入组合 i 对应的输出。
    组合的编号把第一个输入当作最高位。"""
    c = Circuit(*names)
    c.outputs.append(build_sop(c, minterms(table)))
    return c
