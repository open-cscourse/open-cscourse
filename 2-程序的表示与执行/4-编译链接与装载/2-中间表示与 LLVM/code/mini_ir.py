"""最小中间表示演进实验：三地址码、控制流图、SSA 构造与两遍优化流水线。"""

from dataclasses import dataclass, field
import copy

TERMINATORS = {"br", "br_cond", "ret"}
PURE_OPS = {"const", "copy", "add", "sub", "mul", "lt", "phi"}


@dataclass
class Instruction:
    op: str
    dest: str | None
    args: list = field(default_factory=list)

    def operands(self) -> list:
        if self.op == "phi":
            return [val for _, val in self.args]
        if self.op == "br_cond":
            return [self.args[0]]
        if self.op == "br":
            return []
        return list(self.args)

    def format(self) -> str:
        if self.op == "phi":
            pairs = ", ".join(f"[{v}, %{lbl}]" for lbl, v in self.args)
            return f"%{self.dest} = phi {pairs}"
        if self.op == "br_cond":
            c, t_lbl, f_lbl = self.args
            c_str = f"%{c}" if isinstance(c, str) else str(c)
            return f"br_cond {c_str}, %{t_lbl}, %{f_lbl}"
        if self.op == "br":
            return f"br %{self.args[0]}"
        if self.op == "ret":
            v = self.args[0]
            return f"ret %{v}" if isinstance(v, str) else f"ret {v}"
        rhs = ", ".join(f"%{a}" if isinstance(a, str) else str(a) for a in self.args)
        return f"%{self.dest} = {self.op} {rhs}"


@dataclass
class BasicBlock:
    label: str
    instrs: list[Instruction] = field(default_factory=list)
    preds: list[str] = field(default_factory=list)
    succs: list[str] = field(default_factory=list)


@dataclass
class Function:
    name: str
    params: list[str]
    blocks: list[BasicBlock]

    def block_map(self) -> dict[str, BasicBlock]:
        return {b.label: b for b in self.blocks}

    def instr_count(self) -> int:
        return sum(len(b.instrs) for b in self.blocks)


def slice_basic_blocks(name: str, params: list[str], stream: list[tuple]) -> Function:
    """按首指令（leader）规则将线性三地址码切分为基本块并连接控制流图。"""
    blocks: list[BasicBlock] = []
    current: BasicBlock | None = None
    for op, dest, args in stream:
        if op == "label":
            current = BasicBlock(label=dest)
            blocks.append(current)
            continue
        if current is None:
            current = BasicBlock(label="entry")
            blocks.append(current)
        current.instrs.append(Instruction(op=op, dest=dest, args=list(args)))
        if op in TERMINATORS:
            current = None

    bmap = {b.label: b for b in blocks}
    for b in blocks:
        term = b.instrs[-1]
        if term.op == "br":
            b.succs = [term.args[0]]
        elif term.op == "br_cond":
            b.succs = [term.args[1], term.args[2]]
        for s in b.succs:
            bmap[s].preds.append(b.label)
    return Function(name=name, params=list(params), blocks=blocks)


def reverse_postorder(fn: Function) -> list[str]:
    bmap = fn.block_map()
    visited: set[str] = set()
    order: list[str] = []

    def dfs(lbl: str) -> None:
        visited.add(lbl)
        for s in bmap[lbl].succs:
            if s not in visited:
                dfs(s)
        order.append(lbl)

    dfs(fn.blocks[0].label)
    order.reverse()
    return order


def compute_idom(fn: Function) -> dict[str, str | None]:
    """用逆后序迭代交集算法求每个基本块的直接支配节点（idom）。"""
    rpo = reverse_postorder(fn)
    rank = {lbl: idx for idx, lbl in enumerate(rpo)}
    bmap = fn.block_map()
    entry = rpo[0]
    idom: dict[str, str | None] = {entry: None}

    def intersect(b1: str, b2: str) -> str:
        f1, f2 = b1, b2
        while f1 != f2:
            while rank[f1] > rank[f2]:
                f1 = idom[f1]  # type: ignore[assignment]
            while rank[f2] > rank[f1]:
                f2 = idom[f2]  # type: ignore[assignment]
        return f1

    changed = True
    while changed:
        changed = False
        for lbl in rpo[1:]:
            ready = [p for p in bmap[lbl].preds if p in idom]
            new_idom = ready[0]
            for p in ready[1:]:
                new_idom = intersect(p, new_idom)
            if idom.get(lbl) != new_idom:
                idom[lbl] = new_idom
                changed = True
    return idom


def compute_dominance_frontier(
    fn: Function, idom: dict[str, str | None]
) -> dict[str, set[str]]:
    """沿前驱回溯至直接支配节点，收集每个基本块的支配边界（DF）。"""
    df: dict[str, set[str]] = {b.label: set() for b in fn.blocks}
    for b in fn.blocks:
        if len(b.preds) >= 2:
            for p in b.preds:
                runner: str | None = p
                while runner is not None and runner != idom[b.label]:
                    df[runner].add(b.label)
                    runner = idom[runner]
    return df


def find_cross_block_vars(fn: Function) -> tuple[set[str], dict[str, set[str]]]:
    """找出跨基本块读取的变量集合及其定义所在的基本块。"""
    global_vars: set[str] = set()
    def_blocks: dict[str, set[str]] = {}
    param_set = set(fn.params)
    for b in fn.blocks:
        killed: set[str] = set()
        for inst in b.instrs:
            for opnd in inst.operands():
                if isinstance(opnd, str) and opnd not in param_set and opnd not in killed:
                    global_vars.add(opnd)
            if inst.dest is not None:
                killed.add(inst.dest)
                def_blocks.setdefault(inst.dest, set()).add(b.label)
    return global_vars, def_blocks


def convert_to_ssa(orig_fn: Function) -> Function:
    """在迭代支配边界上插入 phi 函数，并沿支配树深度优先重命名变量版本。"""
    fn = copy.deepcopy(orig_fn)
    bmap = fn.block_map()
    idom = compute_idom(fn)
    df = compute_dominance_frontier(fn, idom)
    global_vars, def_blocks = find_cross_block_vars(fn)

    # 1. 在迭代支配边界插入汇合点 phi 指令
    phi_vars_at: dict[str, set[str]] = {b.label: set() for b in fn.blocks}
    for var in sorted(global_vars):
        worklist = list(sorted(def_blocks.get(var, set())))
        while worklist:
            blk = worklist.pop(0)
            for frontier in sorted(df[blk]):
                if var not in phi_vars_at[frontier]:
                    phi_vars_at[frontier].add(var)
                    phi_args = [[p, var] for p in bmap[frontier].preds]
                    pos = sum(1 for x in bmap[frontier].instrs if x.op == "phi")
                    bmap[frontier].instrs.insert(pos, Instruction("phi", var, phi_args))
                    if frontier not in def_blocks.get(var, set()):
                        worklist.append(frontier)

    # 2. 构建支配树子节点列表并按栈重命名每个定义为唯一版本
    dom_children: dict[str, list[str]] = {b.label: [] for b in fn.blocks}
    for b in fn.blocks:
        parent = idom.get(b.label)
        if parent is not None:
            dom_children[parent].append(b.label)

    counters: dict[str, int] = {}
    stacks: dict[str, list[str]] = {p: [p] for p in fn.params}

    def fresh_name(base: str) -> str:
        idx = counters.get(base, 0)
        counters[base] = idx + 1
        ver = f"{base}.{idx}"
        stacks.setdefault(base, []).append(ver)
        return ver

    def rename_block(lbl: str) -> None:
        blk = bmap[lbl]
        pushed: list[str] = []
        for inst in blk.instrs:
            if inst.op != "phi":
                if inst.op == "br_cond":
                    c = inst.args[0]
                    if isinstance(c, str):
                        inst.args[0] = stacks[c][-1]
                elif inst.op != "br":
                    inst.args = [
                        stacks[a][-1] if isinstance(a, str) else a for a in inst.args
                    ]
            if inst.dest is not None:
                base = inst.dest
                inst.dest = fresh_name(base)
                pushed.append(base)

        for succ_lbl in blk.succs:
            for s_inst in bmap[succ_lbl].instrs:
                if s_inst.op != "phi":
                    break
                for pair in s_inst.args:
                    if pair[0] == lbl and isinstance(pair[1], str):
                        base = pair[1].split(".")[0]
                        pair[1] = stacks[base][-1]

        for child in dom_children[lbl]:
            rename_block(child)
        for base in pushed:
            stacks[base].pop()

    rename_block(fn.blocks[0].label)
    return fn


def build_def_use(
    fn: Function,
) -> tuple[dict[str, Instruction], dict[str, list[Instruction]]]:
    """构建 SSA 上的显式唯一定义表（def_map）与使用列表（uses_map）。"""
    def_map: dict[str, Instruction] = {}
    uses_map: dict[str, list[Instruction]] = {p: [] for p in fn.params}
    for b in fn.blocks:
        for inst in b.instrs:
            if inst.dest is not None:
                def_map[inst.dest] = inst
                uses_map.setdefault(inst.dest, [])
    for b in fn.blocks:
        for inst in b.instrs:
            for opnd in inst.operands():
                if isinstance(opnd, str):
                    uses_map.setdefault(opnd, []).append(inst)
    return def_map, uses_map


def eval_const_op(op: str, vals: list[int]) -> int | None:
    if op in ("const", "copy"):
        return vals[0]
    if op == "add":
        return vals[0] + vals[1]
    if op == "sub":
        return vals[0] - vals[1]
    if op == "mul":
        return vals[0] * vals[1]
    if op == "lt":
        return 1 if vals[0] < vals[1] else 0
    return None


class AnalysisManager:
    """按需计算并缓存支配树与定义-使用链，支持转换遍后的失效清理。"""

    def __init__(self) -> None:
        self._cache: dict[str, object] = {}

    def get_def_use(self, fn: Function):
        if "def_use" not in self._cache:
            self._cache["def_use"] = build_def_use(fn)
        return self._cache["def_use"]

    def get_idom(self, fn: Function):
        if "idom" not in self._cache:
            self._cache["idom"] = compute_idom(fn)
        return self._cache["idom"]

    def invalidate(self, preserved: set[str]) -> None:
        for key in list(self._cache.keys()):
            if key not in preserved:
                del self._cache[key]


class ConstantPropagationPass:
    """沿 SSA 的定义-使用链折叠并传播编译期常量。"""

    name = "const-prop"

    def run(self, fn: Function, am: AnalysisManager) -> set[str]:
        def_map, uses_map = am.get_def_use(fn)
        worklist = list(def_map.values())
        known: dict[str, int] = {}

        while worklist:
            inst = worklist.pop(0)
            if inst.dest is None or inst.dest in known or inst.op not in PURE_OPS:
                continue
            if inst.op == "phi":
                vals = [v for _, v in inst.args]
                if all(isinstance(v, int) for v in vals) and len(set(vals)) == 1:
                    cval = vals[0]
                else:
                    continue
            else:
                if not all(isinstance(a, int) for a in inst.args):
                    continue
                cval = eval_const_op(inst.op, inst.args)
                if cval is None:
                    continue

            var = inst.dest
            known[var] = cval
            for user in list(uses_map.get(var, [])):
                if user.op == "phi":
                    for pair in user.args:
                        if pair[1] == var:
                            pair[1] = cval
                elif user.op == "br_cond":
                    if user.args[0] == var:
                        user.args[0] = cval
                elif user.op != "br":
                    user.args = [cval if a == var else a for a in user.args]
                worklist.append(user)

        return {"idom"}  # 仅改写操作数，保留控制流图与支配树缓存


class DeadCodeEliminationPass:
    """利用 SSA 显式使用计数，在常数级单步代价内连锁消除无用指令。"""

    name = "dce"

    def run(self, fn: Function, am: AnalysisManager) -> set[str]:
        def_map, uses_map = am.get_def_use(fn)
        use_cnt = {v: len(u) for v, u in uses_map.items()}
        worklist = [
            v for v, inst in def_map.items()
            if use_cnt.get(v, 0) == 0 and inst.op in PURE_OPS
        ]
        dead_vars: set[str] = set()

        while worklist:
            var = worklist.pop()
            if var in dead_vars or var not in def_map:
                continue
            dead_vars.add(var)
            inst = def_map[var]
            for opnd in inst.operands():
                if isinstance(opnd, str) and opnd in use_cnt:
                    use_cnt[opnd] -= 1
                    if (
                        use_cnt[opnd] == 0
                        and opnd in def_map
                        and def_map[opnd].op in PURE_OPS
                    ):
                        worklist.append(opnd)

        for b in fn.blocks:
            b.instrs = [i for i in b.instrs if i.dest not in dead_vars]
        return {"idom"}  # 基本块拓扑未变，支配树缓存依然有效


class PassManager:
    def __init__(self, passes: list) -> None:
        self.passes = passes

    def run(self, fn: Function, am: AnalysisManager | None = None) -> AnalysisManager:
        am = am or AnalysisManager()
        for p in self.passes:
            preserved = p.run(fn, am)
            am.invalidate(preserved)
        return am


def interp_ir(fn: Function, arg_values: dict[str, int]) -> tuple[int, int]:
    """解释执行三地址码或 SSA 函数，返回 (返回值, 动态执行指令数)。"""
    env = dict(arg_values)
    bmap = fn.block_map()
    prev_lbl: str | None = None
    curr_lbl = fn.blocks[0].label
    steps = 0

    def val(x) -> int:
        return env[x] if isinstance(x, str) else int(x)

    while True:
        blk = bmap[curr_lbl]
        phi_updates: dict[str, int] = {}
        idx = 0
        while idx < len(blk.instrs) and blk.instrs[idx].op == "phi":
            inst = blk.instrs[idx]
            steps += 1
            for pred, src in inst.args:
                if pred == prev_lbl:
                    phi_updates[inst.dest] = val(src)  # type: ignore[index]
                    break
            idx += 1
        env.update(phi_updates)

        for inst in blk.instrs[idx:]:
            steps += 1
            if inst.op == "ret":
                return val(inst.args[0]), steps
            if inst.op == "br":
                prev_lbl, curr_lbl = curr_lbl, inst.args[0]
                break
            if inst.op == "br_cond":
                c, t_lbl, f_lbl = inst.args
                nxt = t_lbl if val(c) != 0 else f_lbl
                prev_lbl, curr_lbl = curr_lbl, nxt
                break
            res = eval_const_op(inst.op, [val(a) for a in inst.args])
            assert res is not None and inst.dest is not None
            env[inst.dest] = res


SUM_STEP_TAC = [
    ("label", "entry", []),
    ("mul", "scale", [2, 3]),
    ("add", "step", ["scale", 4]),
    ("mul", "dead", ["step", 5]),
    ("add", "dead2", ["dead", 1]),
    ("copy", "acc", [0]),
    ("copy", "i", [0]),
    ("br", None, ["loop_cond"]),
    ("label", "loop_cond", []),
    ("lt", "cmp0", ["i", "n"]),
    ("br_cond", None, ["cmp0", "loop_body", "loop_end"]),
    ("label", "loop_body", []),
    ("lt", "cmp1", ["i", 4]),
    ("br_cond", None, ["cmp1", "then_blk", "else_blk"]),
    ("label", "then_blk", []),
    ("add", "acc", ["acc", "step"]),
    ("br", None, ["if_merge"]),
    ("label", "else_blk", []),
    ("add", "acc", ["acc", 1]),
    ("br", None, ["if_merge"]),
    ("label", "if_merge", []),
    ("add", "i", ["i", 1]),
    ("br", None, ["loop_cond"]),
    ("label", "loop_end", []),
    ("ret", None, ["acc"]),
]
