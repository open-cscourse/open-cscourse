"""轻量级 LLVM IR (.ll) 四级容器解析器、Value-Use 引用链构建器与解释执行器。"""

from dataclasses import dataclass, field
import re


@dataclass
class LLUse:
    user: "LLInstruction"
    value_name: str
    operand_index: int


@dataclass
class LLValue:
    name: str
    ty: str
    uses: list[LLUse] = field(default_factory=list)


@dataclass
class LLInstruction(LLValue):
    opcode: str = ""
    operands: list = field(default_factory=list)
    parent: "LLBasicBlock | None" = None


@dataclass
class LLBasicBlock(LLValue):
    instrs: list[LLInstruction] = field(default_factory=list)
    parent: "LLFunction | None" = None

    def terminator(self) -> LLInstruction:
        return self.instrs[-1]


@dataclass
class LLFunction(LLValue):
    params: list[LLValue] = field(default_factory=list)
    blocks: list[LLBasicBlock] = field(default_factory=list)
    parent: "LLModule | None" = None

    def instr_count(self) -> int:
        return sum(len(b.instrs) for b in self.blocks)


@dataclass
class LLModule:
    name: str
    functions: list[LLFunction] = field(default_factory=list)


def _atom(tok: str):
    tok = tok.strip()
    if tok.startswith("%"):
        return tok
    return int(tok)


def parse_ll_module(text: str, module_name: str = "demo.ll") -> LLModule:
    """解析教学子集 .ll 文本，建立 Module/Function/BasicBlock/Instruction 与 Use 链。"""
    mod = LLModule(name=module_name)
    cur_fn: LLFunction | None = None
    cur_bb: LLBasicBlock | None = None
    values: dict[str, LLValue] = {}

    for raw in text.splitlines():
        line = raw.split(";", 1)[0].strip()
        if not line:
            continue
        m_def = re.match(r"^define\s+(\w+)\s+(@[\w.]+)\(([^)]*)\)\s*\{$", line)
        if m_def:
            ret_ty, fn_name, arg_str = m_def.groups()
            params: list[LLValue] = []
            values = {}
            if arg_str.strip():
                for part in arg_str.split(","):
                    aty, aname = part.strip().split()
                    pv = LLValue(name=aname, ty=aty)
                    params.append(pv)
                    values[aname] = pv
            cur_fn = LLFunction(name=fn_name, ty=ret_ty, params=params, parent=mod)
            mod.functions.append(cur_fn)
            cur_bb = None
            continue
        if line == "}":
            cur_fn = None
            cur_bb = None
            continue
        if line.endswith(":") and cur_fn is not None:
            lbl = "%" + line[:-1].strip()
            cur_bb = LLBasicBlock(name=lbl, ty="label", parent=cur_fn)
            cur_fn.blocks.append(cur_bb)
            values[lbl] = cur_bb
            continue
        if cur_bb is None:
            continue

        inst: LLInstruction
        if "=" in line:
            lhs, rhs = [x.strip() for x in line.split("=", 1)]
            if rhs.startswith("alloca "):
                ty = rhs.split()[1].rstrip(",")
                inst = LLInstruction(name=lhs, ty="ptr", opcode="alloca", operands=[ty])
            elif rhs.startswith("load "):
                m = re.match(r"^load\s+(\w+),\s*ptr\s+(%[\w.]+)", rhs)
                assert m is not None
                inst = LLInstruction(
                    name=lhs, ty=m.group(1), opcode="load", operands=[m.group(2)]
                )
            elif rhs.startswith("icmp "):
                m = re.match(r"^icmp\s+(\w+)\s+(\w+)\s+([^,]+),\s*([^\s,]+)", rhs)
                assert m is not None
                cond, _, a, b = m.groups()
                inst = LLInstruction(
                    name=lhs, ty="i1", opcode=f"icmp_{cond}", operands=[_atom(a), _atom(b)]
                )
            elif rhs.startswith("phi "):
                m = re.match(r"^phi\s+(\w+)\s+(.*)$", rhs)
                assert m is not None
                ty, pairs_s = m.groups()
                pairs = re.findall(r"\[\s*([^,\s]+)\s*,\s*(%[\w.]+)\s*\]", pairs_s)
                ops = [(_atom(v), lbl) for v, lbl in pairs]
                inst = LLInstruction(name=lhs, ty=ty, opcode="phi", operands=ops)
            else:
                m = re.match(r"^(\w+)\s+(\w+)\s+([^,]+),\s*([^\s,]+)", rhs)
                assert m is not None
                op, ty, a, b = m.groups()
                inst = LLInstruction(
                    name=lhs, ty=ty, opcode=op, operands=[_atom(a), _atom(b)]
                )
            values[lhs] = inst
        elif line.startswith("store "):
            m = re.match(r"^store\s+\w+\s+([^,]+),\s*ptr\s+(%[\w.]+)", line)
            assert m is not None
            inst = LLInstruction(
                name="", ty="void", opcode="store", operands=[_atom(m.group(1)), m.group(2)]
            )
        elif line.startswith("br i1 "):
            m = re.match(
                r"^br\s+i1\s+([^,]+),\s*label\s+(%[\w.]+),\s*label\s+(%[\w.]+)", line
            )
            assert m is not None
            inst = LLInstruction(
                name="",
                ty="void",
                opcode="br_cond",
                operands=[_atom(m.group(1)), m.group(2), m.group(3)],
            )
        elif line.startswith("br label "):
            m = re.match(r"^br\s+label\s+(%[\w.]+)", line)
            assert m is not None
            inst = LLInstruction(name="", ty="void", opcode="br", operands=[m.group(1)])
        elif line.startswith("ret "):
            m = re.match(r"^ret\s+\w+\s+([^\s]+)", line)
            assert m is not None
            inst = LLInstruction(name="", ty="void", opcode="ret", operands=[_atom(m.group(1))])
        else:
            raise ValueError(f"Unsupported .ll instruction: {line}")

        inst.parent = cur_bb
        cur_bb.instrs.append(inst)

    # 第二遍补齐所有 Value -> Use 反向引用链（含前向跳转与回边 phi）
    if mod.functions:
        for fn in mod.functions:
            vmap: dict[str, LLValue] = {p.name: p for p in fn.params}
            for bb in fn.blocks:
                vmap[bb.name] = bb
                for inst in bb.instrs:
                    if inst.name:
                        vmap[inst.name] = inst
            for bb in fn.blocks:
                for inst in bb.instrs:
                    flat_ops = []
                    if inst.opcode == "phi":
                        for val, lbl in inst.operands:
                            flat_ops.extend([val, lbl])
                    else:
                        flat_ops = list(inst.operands)
                    for idx, opnd in enumerate(flat_ops):
                        if isinstance(opnd, str) and opnd in vmap:
                            vmap[opnd].uses.append(LLUse(inst, opnd, idx))
    return mod


def exec_ll_function(fn: LLFunction, args: list[int]) -> tuple[int, dict[str, int]]:
    """解释执行解析后的 LLFunction，返回 (结果, 动态指令统计)。"""
    env: dict[str, int] = {p.name: v for p, v in zip(fn.params, args)}
    stack_mem: dict[str, int] = {}
    bmap = {b.name: b for b in fn.blocks}
    prev_bb: str | None = None
    curr_bb = fn.blocks[0].name
    stats = {"total": 0, "mem": 0, "phi": 0}

    def val(x) -> int:
        return env[x] if isinstance(x, str) else int(x)

    while True:
        bb = bmap[curr_bb]
        phi_next: dict[str, int] = {}
        idx = 0
        while idx < len(bb.instrs) and bb.instrs[idx].opcode == "phi":
            inst = bb.instrs[idx]
            stats["total"] += 1
            stats["phi"] += 1
            for src, lbl in inst.operands:
                if lbl == prev_bb:
                    phi_next[inst.name] = val(src)
                    break
            idx += 1
        env.update(phi_next)

        for inst in bb.instrs[idx:]:
            stats["total"] += 1
            op = inst.opcode
            if op == "alloca":
                addr = f"slot:{inst.name}"
                env[inst.name] = addr  # type: ignore[assignment]
                stack_mem[addr] = 0
            elif op == "store":
                stats["mem"] += 1
                v, ptr_name = inst.operands
                stack_mem[env[ptr_name]] = val(v)  # type: ignore[index]
            elif op == "load":
                stats["mem"] += 1
                ptr_name = inst.operands[0]
                env[inst.name] = stack_mem[env[ptr_name]]  # type: ignore[index]
            elif op == "add":
                env[inst.name] = val(inst.operands[0]) + val(inst.operands[1])
            elif op == "sub":
                env[inst.name] = val(inst.operands[0]) - val(inst.operands[1])
            elif op == "mul":
                env[inst.name] = val(inst.operands[0]) * val(inst.operands[1])
            elif op == "icmp_slt":
                env[inst.name] = 1 if val(inst.operands[0]) < val(inst.operands[1]) else 0
            elif op == "icmp_eq":
                env[inst.name] = 1 if val(inst.operands[0]) == val(inst.operands[1]) else 0
            elif op == "br":
                prev_bb, curr_bb = curr_bb, inst.operands[0]
                break
            elif op == "br_cond":
                c, t_bb, f_bb = inst.operands
                prev_bb, curr_bb = curr_bb, (t_bb if val(c) != 0 else f_bb)
                break
            elif op == "ret":
                return val(inst.operands[0]), stats
            else:
                raise ValueError(f"Unhandled opcode {op}")
