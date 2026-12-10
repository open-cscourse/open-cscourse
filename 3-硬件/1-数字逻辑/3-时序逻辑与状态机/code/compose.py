# 只用与非门搭出其他逻辑。每个函数在电路 c 里加入若干个门，
# 并返回结果那根线的名字。

def not_(c, a):
    return c.nand(a, a)               # 两个输入接在一起

def and_(c, *ins):
    return not_(c, c.nand(*ins))      # 与非之后再取反

def or_(c, *ins):
    return c.nand(*[not_(c, a) for a in ins])    # 德摩根定律：a 或 b 等于 非（非a 与 非b）

def xor_(c, a, b):
    n = c.nand(a, b)
    return c.nand(c.nand(a, n), c.nand(b, n))    # 异或，四个与非门
