from dataclasses import dataclass, field
from typing import Dict, List, Optional, Set, Tuple


@dataclass(frozen=True)
class Expr:
    op: str
    children: Tuple["Expr", ...] = ()
    val: str = ""


def select_tile(node: Expr, allow_complex: bool = True) -> Tuple[int, List[str]]:
    memo: Dict[Expr, Tuple[int, List[str]]] = {}

    def dp(u: Expr) -> Tuple[int, List[str]]:
        if u in memo:
            return memo[u]
        if u.op == "reg":
            return 0, []
        if u.op == "const":
            return 1, [f"mov_imm {u.val}"]

        candidates: List[Tuple[int, List[str]]] = []

        # Base 1-node patterns
        child_cost = sum(dp(c)[0] for c in u.children)
        child_code = [ins for c in u.children for ins in dp(c)[1]]
        base_table = {"add": 1, "shl": 1, "mul": 3, "load": 4}
        if u.op == "shl" and u.children[1].op == "const":
            c0_cost, c0_code = dp(u.children[0])
            candidates.append((c0_cost + 1, c0_code + [f"shl_imm << {u.children[1].val}"]))
        elif u.op in base_table:
            candidates.append((child_cost + base_table[u.op], child_code + [u.op]))

        if allow_complex:
            # Pattern 1: load(add(base, shl(idx, const(2)))) -> ldr_scaled (cost 4)
            if (u.op == "load" and u.children[0].op == "add"
                    and u.children[0].children[1].op == "shl"
                    and u.children[0].children[1].children[1].op == "const"
                    and u.children[0].children[1].children[1].val == "2"):
                base_n = u.children[0].children[0]
                idx_n = u.children[0].children[1].children[0]
                cb, code_b = dp(base_n)
                ci, code_i = dp(idx_n)
                candidates.append((cb + ci + 4, code_b + code_i + ["ldr_scaled [base + idx*4]"]))

            # Pattern 2: add(acc, mul(x, y)) -> madd (cost 3)
            if u.op == "add" and u.children[1].op == "mul":
                acc_n = u.children[0]
                x_n, y_n = u.children[1].children
                ca, code_a = dp(acc_n)
                cx, code_x = dp(x_n)
                cy, code_y = dp(y_n)
                candidates.append((ca + cx + cy + 3, code_a + code_x + code_y + ["madd acc, x, y"]))

        best = min(candidates, key=lambda item: (item[0], len(item[1])))
        memo[u] = best
        return best

    return dp(node)


@dataclass(frozen=True)
class VInst:
    dst: Optional[str]
    uses: Tuple[str, ...]


def build_interference(code: List[VInst], live_out: Set[str]) -> Dict[str, Set[str]]:
    vregs: Set[str] = set(live_out)
    for ins in code:
        if ins.dst:
            vregs.add(ins.dst)
        vregs.update(ins.uses)
    adj: Dict[str, Set[str]] = {v: set() for v in vregs}

    live = set(live_out)
    for ins in reversed(code):
        if ins.dst:
            for other in live:
                if other != ins.dst:
                    adj[ins.dst].add(other)
                    adj[other].add(ins.dst)
            live.discard(ins.dst)
        live.update(ins.uses)
        live_list = sorted(live)
        for i, u in enumerate(live_list):
            for w in live_list[i + 1:]:
                adj[u].add(w)
                adj[w].add(u)
    return adj


def allocate_registers(adj: Dict[str, Set[str]], weights: Dict[str, float],
                       k: int) -> Dict[str, str]:
    remaining: Set[str] = set(adj.keys())
    stack: List[str] = []

    while remaining:
        low_deg = sorted(v for v in remaining if len(adj[v] & remaining) < k)
        if low_deg:
            pick = low_deg[0]
        else:
            pick = min(
                sorted(remaining),
                key=lambda v: weights.get(v, 1.0) / max(len(adj[v] & remaining), 1),
            )
        remaining.remove(pick)
        stack.append(pick)

    assignment: Dict[str, str] = {}
    while stack:
        v = stack.pop()
        forbidden = {assignment[n] for n in adj[v] if n in assignment and assignment[n] != "SPILLED"}
        chosen = next((f"r{c}" for c in range(k) if f"r{c}" not in forbidden), "SPILLED")
        assignment[v] = chosen
    return assignment


@dataclass(frozen=True)
class SchedInst:
    idx: int
    text: str
    dst: Optional[str]
    uses: Tuple[str, ...]
    latency: int


def simulate_in_order(insts: List[SchedInst]) -> int:
    ready_at: Dict[str, int] = {}
    cycle = 0
    for ins in insts:
        start = max([cycle] + [ready_at.get(u, 0) for u in ins.uses])
        cycle = start
        if ins.dst:
            ready_at[ins.dst] = cycle + ins.latency
        cycle += 1
    return max([cycle] + list(ready_at.values()))


def list_schedule(insts: List[SchedInst]) -> Tuple[List[Tuple[int, SchedInst]], int]:
    n = len(insts)
    deps: List[List[Tuple[int, int]]] = [[] for _ in range(n)]
    preds: List[Set[int]] = [set() for _ in range(n)]
    last_def: Dict[str, int] = {}
    last_uses: Dict[str, List[int]] = {}

    for i, ins in enumerate(insts):
        for u in ins.uses:
            if u in last_def:
                p = last_def[u]
                deps[p].append((i, insts[p].latency))
                preds[i].add(p)
            last_uses.setdefault(u, []).append(i)
        if ins.dst:
            if ins.dst in last_def:
                p = last_def[ins.dst]
                deps[p].append((i, 1))
                preds[i].add(p)
            for p in last_uses.get(ins.dst, []):
                if p != i:
                    deps[p].append((i, 1))
                    preds[i].add(p)
            last_def[ins.dst] = i
            last_uses[ins.dst] = []

    priority = [0] * n
    for i in range(n - 1, -1, -1):
        priority[i] = max(
            [insts[i].latency] + [lat + priority[nxt] for nxt, lat in deps[i]]
        )

    unscheduled: Set[int] = set(range(n))
    issue_time: Dict[int, int] = {}
    schedule: List[Tuple[int, SchedInst]] = []
    cycle = 0

    while unscheduled:
        ready = [
            i for i in unscheduled
            if all(
                p in issue_time and issue_time[p] + lat <= cycle
                for p in preds[i]
                for nxt, lat in deps[p] if nxt == i
            )
        ]
        if ready:
            pick = max(ready, key=lambda i: (priority[i], -i))
            unscheduled.remove(pick)
            issue_time[pick] = cycle
            schedule.append((cycle, insts[pick]))
        cycle += 1

    makespan = max(c + ins.latency for c, ins in schedule)
    return schedule, makespan


if __name__ == "__main__":
    tree = Expr("add", (
        Expr("load", (
            Expr("add", (
                Expr("reg", (), "base"),
                Expr("shl", (Expr("reg", (), "idx"), Expr("const", (), "2"))),
            )),
        )),
        Expr("mul", (Expr("reg", (), "a"), Expr("reg", (), "b"))),
    ))
    print("naive tiling:", select_tile(tree, allow_complex=False))
    print("optimal tiling:", select_tile(tree, allow_complex=True))

    vcode = [
        VInst("v_cold", ("arg0",)),
        VInst("v0", ("arg1",)),
        VInst("v1", ("v0",)),
        VInst("v2", ("v0", "v1")),
        VInst("res", ("v0", "v1", "v2", "v_cold")),
    ]
    adj = build_interference(vcode, {"res"})
    weights = {"arg0": 2, "arg1": 2, "v_cold": 1, "v0": 10, "v1": 10, "v2": 10, "res": 5}
    print("regalloc k=3:", allocate_registers(adj, weights, k=3))
    print("regalloc k=4:", allocate_registers(adj, weights, k=4))

    bb = [
        SchedInst(0, "ldr r1, [r_p]", "r1", ("r_p",), 3),
        SchedInst(1, "add r2, r1, 1", "r2", ("r1",), 1),
        SchedInst(2, "ldr r3, [r_q]", "r3", ("r_q",), 3),
        SchedInst(3, "mul r4, r3, r5", "r4", ("r3", "r5"), 2),
        SchedInst(4, "add r6, r2, r4", "r6", ("r2", "r4"), 1),
    ]
    print("in-order cycles:", simulate_in_order(bb))
    sched, span = list_schedule(bb)
    print("list-scheduled cycles:", span, [(c, s.text) for c, s in sched])
