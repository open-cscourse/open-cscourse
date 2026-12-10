"""测试本小节的全部代码：python3 test.py"""
import os, re, glob, sys
from itertools import product
os.chdir(os.path.dirname(os.path.abspath(__file__)))
from inverter import gate_output, INV_UP, INV_DOWN
from cmos import cmos_gate, dual, transistors, NAND, NOR
from gates import Circuit, GATES, check
from compose import not_, and_, or_, xor_
from sop import minterms, from_table
from simplify import simplify, from_table_simplified
from modules import mux2, mux2_bus, decoder, equal
from timing import depth, critical_path, trace

ok = True
def test(name, cond):
    global ok
    print("PASS" if cond else "FAIL", name)
    ok &= bool(cond)

def safe(f):
    try: f(); return True
    except AssertionError as e: print(e); return False

# 开关级：反相器、与非门、或非门的行为和晶体管数
test("开关级反相器", [gate_output(INV_UP, INV_DOWN, {"A": a}) for a in (0, 1)] == [1, 0])
for name, net, f in (("与非", NAND, lambda a, b: 1 - (a & b)), ("或非", NOR, lambda a, b: 1 - (a | b))):
    test(f"开关级{name}门", all(cmos_gate(net, {"A": a, "B": b}) == f(a, b) for a, b in product((0, 1), repeat=2)))
    test(f"{name}门的上拉网络是下拉网络的对偶，共 4 个晶体管", transistors(net) + transistors(dual(net)) == 4)
test("开关级的门与模拟器里的门一致",
     all(cmos_gate(NAND, {"A": a, "B": b}) == GATES["nand"](a, b) and
         cmos_gate(NOR, {"A": a, "B": b}) == GATES["nor"](a, b) for a, b in product((0, 1), repeat=2)))
test("与门需要 6 个晶体管（与非门加反相器）", transistors(NAND) * 2 + 2 == 6)

# 网表与求值
c = Circuit("a", "b"); c.outputs.append(c.nand("a", "b"))
test("与非门真值表", c.truth_table() == [((0, 0), (1,)), ((0, 1), (1,)), ((1, 0), (1,)), ((1, 1), (0,))])
c = Circuit("a", "b"); c.outputs.append(c.nor("a", "b"))
test("或非门真值表", [o for _, o in c.truth_table()] == [(1,), (0,), (0,), (0,)])

# 正文里的网表例子（netlist.typ 画的也是它）
c = Circuit("a", "b", "c"); c.outputs.append(c.nor(c.nand("a", "b"), "c"))
test("网表的例子", c.inputs == ["a", "b", "c"] and c.outputs == ["g1"] and
     c.gates == {"g0": ("nand", ["a", "b"]), "g1": ("nor", ["g0", "c"])})

# 用与非门搭出其他门
def one(f, n):
    c = Circuit(*"abc"[:n]); c.outputs.append(f(c, *c.inputs)); return c
test("非", safe(lambda: check(one(not_, 1), lambda a: (1 - a,))) and one(not_, 1).size() == 1)
test("与", safe(lambda: check(one(and_, 2), lambda a, b: (a & b,))) and one(and_, 2).size() == 2)
test("或", safe(lambda: check(one(or_, 2), lambda a, b: (a | b,))) and one(or_, 2).size() == 3)
test("异或", safe(lambda: check(one(xor_, 2), lambda a, b: (a ^ b,))) and one(xor_, 2).size() == 4)
test("三输入或", safe(lambda: check(one(or_, 3), lambda a, b, c: (a | b | c,))))

# 从真值表生成积之和电路；多数表决函数，也就是全加器的进位输出
MAJ = [1 if bin(i).count("1") >= 2 else 0 for i in range(8)]
maj = lambda a, b, c: (int(a + b + c >= 2),)
test("最小项", minterms(MAJ) == ["011", "101", "110", "111"])
raw = from_table("abc", MAJ)
test("积之和电路与真值表一致", safe(lambda: check(raw, maj)))
test("化简前共 8 个门", raw.size() == 8)
small = from_table_simplified("abc", MAJ)
test("化简结果", sorted(simplify(minterms(MAJ))) == ["-11", "1-1", "11-"])
test("化简后的电路与真值表一致且只有 4 个门", safe(lambda: check(small, maj)) and small.size() == 4)

# 四变量的例子：既有重叠的圈，也有只出现一次的项
F4 = [1 if i in (0, 1, 2, 5, 8, 9, 10) else 0 for i in range(16)]
f4 = lambda a, b, c, d: (F4[a * 8 + b * 4 + c * 2 + d],)
test("四变量化简", sorted(simplify(minterms(F4))) == ["-0-0", "-00-", "0-01"])
raw4, small4 = from_table("abcd", F4), from_table_simplified("abcd", F4)
test("四变量电路正确", safe(lambda: check(raw4, f4)) and safe(lambda: check(small4, f4)))
test("四变量门数 12 化为 8", (raw4.size(), small4.size()) == (12, 8))
# 对每一个三变量函数（共 256 个）验证化简不改变功能，且不会变多
good = True
for k in range(256):
    t = [(k >> i) & 1 for i in range(8)]
    a, b = from_table("abc", t), from_table_simplified("abc", t)
    good &= a.truth_table() == b.truth_table() and b.size() <= a.size()
test("全部 256 个三变量函数化简后功能不变", good)
test("常数函数", from_table_simplified("ab", [0] * 4)(1, 1) == (0,) and from_table_simplified("ab", [1] * 4)(0, 1) == (1,))

# 常用模块
c = Circuit("s", "a", "b"); c.outputs.append(mux2(c, "s", "a", "b"))
test("二选一选择器", safe(lambda: check(c, lambda s, a, b: (b if s else a,))) and c.size() == 4)
sel = from_table("sab", [0, 0, 1, 1, 0, 1, 0, 1])
test("按真值表生成的选择器与手工搭的功能相同", sel.truth_table() == c.truth_table())
test("化简后的选择器", from_table_simplified("sab", [0, 0, 1, 1, 0, 1, 0, 1]).truth_table() == c.truth_table())
c = Circuit("s", *[f"x{i}" for i in range(4)], *[f"y{i}" for i in range(4)])
c.outputs += mux2_bus(c, "s", c.inputs[1:5], c.inputs[5:])
test("四位选择器", c.size() == 13 and all(
    c(s, *x, *y) == (tuple(y) if s else tuple(x))
    for s, x, y in product((0, 1), product((0, 1), repeat=4), [(1, 0, 1, 1), (0, 1, 1, 0)])))
c = Circuit("s1", "s0"); c.outputs += decoder(c, c.inputs)
test("二到四译码器", safe(lambda: check(c, lambda a, b: tuple(int(a * 2 + b == i) for i in range(4)))) and c.size() == 6)
c = Circuit("s2", "s1", "s0"); c.outputs += decoder(c, c.inputs)
test("三到八译码器", safe(lambda: check(c, lambda *s: tuple(int(s[0] * 4 + s[1] * 2 + s[2] == i) for i in range(8)))))
c = Circuit("a1", "a0", "b1", "b0"); c.outputs.append(equal(c, c.inputs[:2], c.inputs[2:]))
test("两位相等比较器", safe(lambda: check(c, lambda a1, a0, b1, b0: (int((a1, a0) == (b1, b0)),))) and c.size() == 9)

# 延迟
c = Circuit("s", "a", "b"); c.outputs.append(mux2(c, "s", "a", "b"))
test("选择器最长路径上有 3 个门", depth(c) == 3 and critical_path(c) == ["s", "g0", "g1", "g3"])
test("二选一选择器的路径经过反相器", critical_path(c)[1] == "g0")
c = Circuit("a1", "a0", "b1", "b0"); c.outputs.append(equal(c, c.inputs[:2], c.inputs[2:]))
test("两位比较器 4 级", depth(c) == 4)
test("积之和电路 3 级，化简后 2 级", (depth(raw), depth(small)) == (3, 2))
# 毛刺：a=b=1 时，s 由 1 变 0，选择器的输出理论上始终是 1，实际却短暂地变成 0
c = Circuit("s", "a", "b"); c.outputs.append(mux2(c, "s", "a", "b"))
test("选择器的毛刺", trace(c, dict(s=1, a=1, b=1), dict(s=0, a=1, b=1), "g3", 4) == [1, 1, 0, 1, 1])
test("输入不变时输出不变", trace(c, dict(s=1, a=0, b=1), dict(s=1, a=0, b=1), "g3", 3) == [1, 1, 1, 1])
test("经过 depth 个时间单位后输出稳定在求值的结果", trace(c, dict(s=1, a=0, b=1), dict(s=0, a=0, b=1), "g3", 5)[3:] == [0, 0, 0])

# glitch.typ 里画的各条线的波形，必须与模拟结果一致
want = {"g0": [0, 1, 1, 1, 1], "g1": [1, 1, 0, 0, 0], "g2": [0, 1, 1, 1, 1], "g3": [1, 1, 0, 1, 1]}
test("毛刺图中的波形", all(trace(c, dict(s=1, a=1, b=1), dict(s=0, a=1, b=1), w, 4) == v for w, v in want.items()))

# 正文里 ```text 块给出的运行结果，必须是 demo.py 的真实输出
import subprocess
demo = subprocess.run([sys.executable, "demo.py"], capture_output=True, text=True, check=True).stdout.split("\n")
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md): continue
    for blk in re.findall(r"```text\n(.*?)\n```", open(md).read(), re.S):
        for line in blk.split("\n"):
            if line not in demo:
                ok = False
                print("FAIL", md, "里的运行结果不是 demo.py 的输出：", line)

# 正文和幻灯片里的每一段 Python 代码，必须逐字出现在某个代码文件中
srcs = [open(f).read() for f in glob.glob("*.py")]
# 幻灯片上的代码可以去掉行尾注释，所以也和去掉行尾注释的版本比较
srcs += [re.sub(r"(\S)[ \t]+#.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md): continue
    for blk in re.findall(r"```python\n(.*?)\n```", open(md).read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
