from itertools import product
from sim import Net
from dff import dff
from register import register, qnames
from simplify import from_table_simplified

# 串口接收器。线路空闲时一直是 1；一帧从一个为 0 的起始位开始，
# 接着是 8 个数据位，最低位在先，最后是一个为 1 的停止位。
# 这里假设时钟的每个周期正好对应线路上的一位，每个周期在位的中央采样一次 rx。
# 状态由阶段 phase 和已经收到的数据位数 count 组成。
IDLE, DATA, STOP = 0, 1, 2

def next_state(phase, count, rx):
    """状态转移函数：由当前状态和输入 rx 给出下一个状态和两个输出。
    shift 为 1 表示这个周期的 rx 要移进移位寄存器；
    done 为 1 表示一帧刚好完整地收完，移位寄存器里的字节有效。"""
    shift = int(phase == DATA)
    done = int(phase == STOP and rx == 1)
    if phase == DATA:
        nphase, ncount = (STOP, 0) if count == 7 else (DATA, count + 1)
    elif phase == IDLE and rx == 0:
        nphase, ncount = DATA, 0          # 起始位
    else:
        nphase, ncount = IDLE, 0          # 空闲时保持；停止位之后回到空闲
    return nphase, ncount, shift, done

def run(rx_bits):
    """让状态机读完一串 rx，返回收到的字节的列表。"""
    phase, count, byte, got = IDLE, 0, 0, []
    for rx in rx_bits:
        nphase, ncount, shift, done = next_state(phase, count, rx)
        if shift: byte = (byte >> 1) | (rx << 7)      # 新的一位从高端移进来
        if done: got.append(byte)
        phase, count = nphase, ncount
    return got

def frame(byte):
    """一个字节对应的一帧：起始位、从低位到高位的 8 个数据位、停止位。"""
    return [0] + [(byte >> i) & 1 for i in range(8)] + [1]

def embed(net, c, ins):
    """把组合电路 c 的全部门复制进网表 net，c 的输入线依次接到 ins，返回它的输出线。"""
    rename = dict(zip(c.inputs, ins))
    for out, (kind, srcs) in c.gates.items():
        rename[out] = net.gate(kind, *[rename[w] for w in srcs])
    return [rename[w] for w in c.outputs]

# 用硬件实现：状态寄存器加上由真值表生成的组合逻辑。
# 状态编码是 phase 的两位加 count 的三位，一共 5 位，最高位在前。
def receiver(c, clk, rx):
    """在网表 c 中搭出接收器，返回 (移位寄存器各位, done 线)。"""
    state = qnames("st", 5)                    # p1 p0 c2 c1 c0
    table = {out: [0] * 64 for out in ("p1", "p0", "c2", "c1", "c0", "shift", "done")}
    for i, (p1, p0, c2, c1, c0, r) in enumerate(product((0, 1), repeat=6)):
        phase, count = 2 * p1 + p0, 4 * c2 + 2 * c1 + c0
        nphase, ncount, shift, done = next_state(phase, count, r)
        # 七个输出依次是下一状态的五位、shift 和 done
        values = (nphase >> 1, nphase & 1, ncount >> 2,
                  (ncount >> 1) & 1, ncount & 1, shift, done)
        for out, v in zip(table, values):
            table[out][i] = v
    names = ("p1", "p0", "c2", "c1", "c0", "rx")
    logic = {}
    for out, t in table.items():
        logic[out] = embed(c, from_table_simplified(names, t), state + [rx])[0]
    for i, out in enumerate(("p1", "p0", "c2", "c1", "c0")):
        dff(c, logic[out], clk, f"st{i}.")
    # 移位寄存器：每一位在 shift 为 1 时换成高一位的值，最高位换成 rx
    sh = qnames("sh", 8)
    register(c, clk, logic["shift"], sh[1:] + [rx], "sh")
    return sh, logic["done"]
