"""流水线深度的简化模型：python3 depth.py"""
T, OVERHEAD = 800, 20           # 全部组合逻辑的延迟，以及每级流水线寄存器带来的额外延迟，单位 ps
BRANCH_FLUSH = 0.1              # 平均每条指令里，有多少比例会引起一次冲刷

def time_per_instruction(n):
    cycle = T / n + OVERHEAD                # 切成 n 级，每级的延迟只有原来的 1/n
    penalty = round(0.6 * n) - 1            # 分支在流水线中部才能判断，n = 5 时损失 2 个周期
    cpi = 1 + BRANCH_FLUSH * penalty
    return cycle, cpi, cycle * cpi

if __name__ == "__main__":
    for n in (1, 5, 10, 20, 40):
        cycle, cpi, t = time_per_instruction(n)
        print(f"{n:3} 级  周期 {cycle:5.0f} ps  CPI {cpi:4.2f}  每条指令 {t:5.0f} ps")
