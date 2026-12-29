from dataclasses import dataclass
from typing import Dict, List, Set, Tuple, Union

Operand = Union[int, str]

OP_COST: Dict[str, int] = {
    "phi": 0, "add": 1, "sub": 1, "shl": 1, "mov": 1,
    "mul": 3, "load": 4, "load_vol": 4, "store": 2, "call": 8,
}
PURE_OPS: Set[str] = {"add", "sub", "mul", "shl", "mov"}


@dataclass(frozen=True)
class Inst:
    dst: str
    op: str
    a: Operand
    b: Operand = 0


def fold_and_reduce(block: List[Inst]) -> List[Inst]:
    consts: Dict[str, int] = {}
    out: List[Inst] = []
    for ins in block:
        a = consts.get(ins.a, ins.a) if isinstance(ins.a, str) else ins.a
        b = consts.get(ins.b, ins.b) if isinstance(ins.b, str) else ins.b
        if ins.op in PURE_OPS and isinstance(a, int) and isinstance(b, int):
            val = (a + b if ins.op == "add" else
                   a - b if ins.op == "sub" else
                   a * b if ins.op == "mul" else
                   a << b if ins.op == "shl" else a)
            consts[ins.dst] = val
            out.append(Inst(ins.dst, "mov", val, 0))
        elif ins.op == "mul" and isinstance(b, int) and b > 0 and (b & (b - 1)) == 0:
            out.append(Inst(ins.dst, "shl", a, b.bit_length() - 1))
        else:
            out.append(Inst(ins.dst, ins.op, a, b))
    return out


def eliminate_cse(block: List[Inst]) -> List[Inst]:
    expr_to_var: Dict[Tuple[str, Operand, Operand], str] = {}
    alias: Dict[str, Operand] = {}
    out: List[Inst] = []
    for ins in block:
        a = alias.get(ins.a, ins.a) if isinstance(ins.a, str) else ins.a
        b = alias.get(ins.b, ins.b) if isinstance(ins.b, str) else ins.b
        if ins.op == "mov":
            alias[ins.dst] = a
            out.append(Inst(ins.dst, "mov", a, 0))
            continue
        if ins.op in PURE_OPS:
            key_a, key_b = (b, a) if ins.op in {"add", "mul"} and str(b) < str(a) else (a, b)
            key = (ins.op, key_a, key_b)
            if key in expr_to_var:
                alias[ins.dst] = expr_to_var[key]
                continue
            expr_to_var[key] = ins.dst
        out.append(Inst(ins.dst, ins.op, a, b))
    return out


def hoist_licm(preheader: List[Inst], loop_body: List[Inst]) -> Tuple[List[Inst], List[Inst]]:
    pre = list(preheader)
    body = list(loop_body)
    changed = True
    while changed:
        changed = False
        loop_defs = {ins.dst for ins in body if ins.dst}
        next_body: List[Inst] = []
        for ins in body:
            uses = [x for x in (ins.a, ins.b) if isinstance(x, str)]
            if ins.op in PURE_OPS and all(u not in loop_defs for u in uses):
                pre.append(ins)
                loop_defs.discard(ins.dst)
                changed = True
            else:
                next_body.append(ins)
        body = next_body
    return pre, body


def eliminate_dce(preheader: List[Inst], loop_body: List[Inst],
                  live_out: Set[str]) -> Tuple[List[Inst], List[Inst]]:
    live = set(live_out)
    for ins in loop_body:
        for x in (ins.a, ins.b):
            if isinstance(x, str):
                live.add(x)

    def sweep(block: List[Inst], live_set: Set[str]) -> List[Inst]:
        kept: List[Inst] = []
        for ins in reversed(block):
            keep = (ins.op not in PURE_OPS) or (ins.dst in live_set)
            if keep:
                kept.append(ins)
                if ins.dst and ins.op != "phi":
                    live_set.discard(ins.dst)
                for x in (ins.a, ins.b):
                    if isinstance(x, str):
                        live_set.add(x)
        kept.reverse()
        return kept

    new_body = sweep(loop_body, live)
    body_uses = {
        x for ins in new_body for x in (ins.a, ins.b) if isinstance(x, str)
    } - {ins.dst for ins in new_body if ins.dst}
    new_pre = sweep(preheader, set(live_out) | body_uses)
    return new_pre, new_body


def estimate_cycles(preheader: List[Inst], loop_body: List[Inst], iters: int) -> int:
    pre_cost = sum(OP_COST[ins.op] for ins in preheader)
    body_cost = sum(OP_COST[ins.op] for ins in loop_body)
    return pre_cost + iters * body_cost


def execute_cfg(preheader: List[Inst], loop_body: List[Inst],
                init_env: Dict[str, int], src_mem: List[int],
                iters: int) -> Tuple[Dict[int, int], List[Tuple[str, int]]]:
    env = dict(init_env)
    dst_mem: Dict[int, int] = {}
    trace: List[Tuple[str, int]] = []

    def val(x: Operand) -> int:
        return env[x] if isinstance(x, str) else x

    def step(ins: Inst, first_iter: bool = False) -> None:
        if ins.op == "phi":
            env[ins.dst] = val(ins.a) if first_iter else val(ins.b)
            return
        a = val(ins.a) if ins.op != "call" else 0
        b = val(ins.b)
        if ins.op == "add":
            env[ins.dst] = a + b
        elif ins.op == "sub":
            env[ins.dst] = a - b
        elif ins.op == "mul":
            env[ins.dst] = a * b
        elif ins.op == "shl":
            env[ins.dst] = a << b
        elif ins.op == "mov":
            env[ins.dst] = a
        elif ins.op in {"load", "load_vol"}:
            if ins.op == "load_vol":
                trace.append(("vol_read", a))
            env[ins.dst] = src_mem[a]
        elif ins.op == "store":
            dst_mem[a] = b
        elif ins.op == "call":
            trace.append((str(ins.a), b))
            env[ins.dst] = b + 1

    for ins in preheader:
        step(ins)
    for it in range(iters):
        for ins in loop_body:
            step(ins, first_iter=(it == 0))
    return dst_mem, trace


def build_stencil_cfg() -> Tuple[List[Inst], List[Inst]]:
    preheader: List[Inst] = [
        Inst("step_k", "add", 3, 5),
    ]
    loop_body: List[Inst] = [
        Inst("col", "phi", 1, "col_next"),
        Inst("base0", "mul", "row", "n"),
        Inst("center", "add", "base0", "col"),
        Inst("base1", "mul", "row", "n"),
        Inst("up_row", "sub", "base1", "n"),
        Inst("up", "add", "up_row", "col"),
        Inst("base2", "mul", "row", "n"),
        Inst("dn_row", "add", "base2", "n"),
        Inst("down", "add", "dn_row", "col"),
        Inst("weight", "mul", "scale", "step_k"),
        Inst("dbg", "mul", "scale", 16),
        Inst("v_up", "load", "up"),
        Inst("v_ct", "load", "center"),
        Inst("v_dn", "load", "down"),
        Inst("s0", "add", "v_up", "v_ct"),
        Inst("s1", "add", "s0", "v_dn"),
        Inst("prod", "mul", "s1", "weight"),
        Inst("", "store", "center", "prod"),
        Inst("col_next", "add", "col", 1),
    ]
    return preheader, loop_body


if __name__ == "__main__":
    pre, body = build_stencil_cfg()
    iters = 100
    env = {"row": 2, "n": 120, "scale": 3}
    src = [i * 2 + 1 for i in range(600)]
    m0, _ = execute_cfg(pre, body, env, src, iters)

    pre1 = fold_and_reduce(pre)
    body1 = fold_and_reduce(pre1 + body)[len(pre1):]
    body2 = eliminate_cse(body1)
    pre3, body3 = hoist_licm(pre1, body2)
    pre4, body4 = eliminate_dce(pre3, body3, set())
    m4, _ = execute_cfg(pre4, body4, env, src, iters)

    assert m0 == m4
    print("baseline:", estimate_cycles(pre, body, iters))
    print("after fold+sr:", estimate_cycles(pre1, body1, iters))
    print("after cse:", estimate_cycles(pre1, body2, iters))
    print("after licm:", estimate_cycles(pre3, body3, iters))
    print("after dce:", estimate_cycles(pre4, body4, iters))
