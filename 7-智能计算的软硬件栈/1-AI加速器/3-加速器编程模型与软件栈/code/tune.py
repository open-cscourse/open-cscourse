"""自动调优器：把 p4.c 的配置空间扫一遍，挑出周期数最少的那一个。python3 tune.py"""
import subprocess, os, itertools

HERE = os.path.dirname(os.path.abspath(__file__))
ORDERS = ["".join(p) for p in itertools.permutations("cpi")]   # 由外到内的三个维度
TCO = [8, 16]                                                  # 一块里的输出通道数
TP = [4, 7, 14, 28]                                            # 输出位置块的边长
TCI = [16, 32]                                                 # 一块里的输入通道数


def build():
    subprocess.run(["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O2", "-o", "p4",
                    "p4.c", "machine.c", "main.c"], cwd=HERE, check=True)


def measure(cfg):
    """跑一个配置，返回周期数与片外字节数；便笺装不下的配置返回 None。"""
    r = subprocess.run(["./p4", *map(str, cfg)], cwd=HERE, capture_output=True, text=True)
    if r.returncode == 3:
        return None                      # 编译期的容量断言在这里变成运行时的退出码
    if r.returncode != 0:
        raise RuntimeError(f"{cfg}: {r.stdout}{r.stderr}")
    f = dict(w.split("=") for w in r.stdout.split() if "=" in w)
    return int(f["kernel"]), int(f["bytes"])


def sweep():
    build()
    out = []
    for cfg in itertools.product(ORDERS, TCO, TP, TCI):
        got = measure(cfg)
        if got is not None:
            out.append((cfg, *got))
    out.sort(key=lambda r: r[1])
    return out


if __name__ == "__main__":
    rows = sweep()
    print(f"扫了 {len(rows)} 个装得下的配置")
    print(f"{'次序':>6}{'输出通道':>8}{'位置块':>7}{'输入通道':>9}{'周期':>8}{'片外字节':>10}")
    for (order, tco, tp, tci), cyc, byt in rows[:8]:
        print(f"{order:>6}{tco:>8}{tp:>7}{tci:>9}{cyc:>8}{byt:>10}")
    print("最差的三个：")
    for (order, tco, tp, tci), cyc, byt in rows[-3:]:
        print(f"{order:>6}{tco:>8}{tp:>7}{tci:>9}{cyc:>8}{byt:>10}")
