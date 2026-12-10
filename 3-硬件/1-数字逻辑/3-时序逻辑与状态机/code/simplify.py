from itertools import combinations
from gates import Circuit
from sop import minterms, build_sop

def merge(a, b):
    """如果两个乘积项恰好在一个位置上一个是 0、一个是 1，
    其余完全相同，就合并成一项，该位置记为 "-"。"""
    diff = [i for i in range(len(a)) if a[i] != b[i]]
    if len(diff) == 1 and "-" not in (a[diff[0]], b[diff[0]]):
        i = diff[0]
        return a[:i] + "-" + a[i + 1:]

def prime_implicants(terms):
    """反复合并相邻的项，直到不能再合并。
    合并不掉的项叫质蕴涵项，也就是卡诺图上最大的圈。"""
    level, primes = set(terms), set()
    while level:
        merged, used = set(), set()
        for a, b in combinations(sorted(level), 2):
            m = merge(a, b)
            if m:
                merged.add(m)
                used |= {a, b}
        primes |= level - used
        level = merged
    return primes

def covers(term, minterm):
    return all(t in ("-", m) for t, m in zip(term, minterm))

def gain(p, minterm_list):
    return sum(covers(p, m) for m in minterm_list)

def uncovered(minterm_list, chosen):
    return [m for m in minterm_list if not any(covers(p, m) for p in chosen)]

def simplify(minterm_list):
    """选出一组质蕴涵项盖住所有最小项：
    先选必不可少的，再贪心地补上盖得最多的。"""
    primes = sorted(prime_implicants(minterm_list))
    chosen = []
    for m in minterm_list:                # 只被一个质蕴涵项盖住的最小项，迫使我们选它
        owners = [p for p in primes if covers(p, m)]
        if len(owners) == 1 and owners[0] not in chosen:
            chosen.append(owners[0])
    left = uncovered(minterm_list, chosen)
    while left:
        best = max(primes, key=lambda p: gain(p, left))
        chosen.append(best)
        left = uncovered(left, [best])
    return chosen

def from_table_simplified(names, table):
    c = Circuit(*names)
    c.outputs.append(build_sop(c, simplify(minterms(table))))
    return c
