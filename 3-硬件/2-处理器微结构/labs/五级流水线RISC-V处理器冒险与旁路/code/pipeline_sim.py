"""Cycle-accurate 5-stage RV32I pipelined processor simulator.

Supports the RV32I core subset (ADD, SUB, ADDI, LW, SW, BEQ, JAL) with four
progressive microarchitecture configurations:
  1. stall_only         : conservative RAW stalling, no forwarding, static NT
  2. alu_forwarding     : EX->EX & MEM->EX ALU forwarding, conservative LW stall
  3. load_use_interlock : full forwarding + 1-cycle load-use interlock bubble
  4. bht_2bit           : full forwarding + interlock + 2-bit saturating BHT/BTB

Includes a golden single-cycle ISA interpreter for architectural equivalence
verification and three realistic microbenchmarks.
"""

from __future__ import annotations

from dataclasses import dataclass, field
from typing import Dict, List, Optional, Sequence, Tuple

MASK32 = 0xFFFFFFFF


def u32(val: int) -> int:
    return val & MASK32


def s32(val: int) -> int:
    val &= MASK32
    return val - 0x100000000 if val & 0x80000000 else val


@dataclass(frozen=True)
class Instruction:
    op: str
    rd: int = 0
    rs1: int = 0
    rs2: int = 0
    imm: int = 0
    raw: str = ""

    @property
    def reg_write(self) -> bool:
        return self.op in ("ADD", "SUB", "ADDI", "LW", "JAL") and self.rd != 0

    @property
    def mem_read(self) -> bool:
        return self.op == "LW"

    @property
    def mem_write(self) -> bool:
        return self.op == "SW"

    @property
    def src_regs(self) -> Tuple[int, ...]:
        if self.op in ("ADD", "SUB", "SW", "BEQ"):
            return tuple(r for r in (self.rs1, self.rs2) if r != 0)
        if self.op in ("ADDI", "LW"):
            return (self.rs1,) if self.rs1 != 0 else ()
        return ()

    def short(self) -> str:
        return self.raw if self.raw else self.op


def _parse_reg(token: str) -> int:
    t = token.strip().rstrip(",").lower()
    if not t.startswith("x"):
        raise ValueError(f"invalid register: {token}")
    idx = int(t[1:])
    if not 0 <= idx < 32:
        raise ValueError(f"register out of range: {token}")
    return idx


def assemble(source: str) -> List[Instruction]:
    """Assemble RV32I subset text with optional labels and # comments."""
    cleaned: List[str] = []
    labels: Dict[str, int] = {}

    for line in source.splitlines():
        code = line.split("#", 1)[0].strip()
        if not code:
            continue
        while ":" in code:
            label, rest = code.split(":", 1)
            labels[label.strip()] = len(cleaned) * 4
            code = rest.strip()
        if code:
            cleaned.append(code)

    program: List[Instruction] = []
    for idx, line in enumerate(cleaned):
        pc = idx * 4
        parts = [p for p in line.replace(",", " ").split() if p]
        op = parts[0].upper()

        if op == "NOP":
            program.append(Instruction("ADDI", rd=0, rs1=0, imm=0, raw="NOP"))
        elif op in ("ADD", "SUB"):
            rd, rs1, rs2 = _parse_reg(parts[1]), _parse_reg(parts[2]), _parse_reg(parts[3])
            program.append(Instruction(op, rd=rd, rs1=rs1, rs2=rs2, raw=line))
        elif op == "ADDI":
            rd, rs1, imm = _parse_reg(parts[1]), _parse_reg(parts[2]), int(parts[3], 0)
            program.append(Instruction(op, rd=rd, rs1=rs1, imm=imm, raw=line))
        elif op in ("LW", "SW"):
            reg = _parse_reg(parts[1])
            addr = parts[2]
            off_s, base_s = addr.split("(", 1)
            imm = int(off_s, 0)
            rs1 = _parse_reg(base_s.rstrip(")"))
            if op == "LW":
                program.append(Instruction("LW", rd=reg, rs1=rs1, imm=imm, raw=line))
            else:
                program.append(Instruction("SW", rs1=rs1, rs2=reg, imm=imm, raw=line))
        elif op == "BEQ":
            rs1, rs2 = _parse_reg(parts[1]), _parse_reg(parts[2])
            target = parts[3]
            imm = labels[target] - pc if target in labels else int(target, 0)
            program.append(Instruction("BEQ", rs1=rs1, rs2=rs2, imm=imm, raw=line))
        elif op == "JAL":
            rd = _parse_reg(parts[1])
            target = parts[2]
            imm = labels[target] - pc if target in labels else int(target, 0)
            program.append(Instruction("JAL", rd=rd, imm=imm, raw=line))
        else:
            raise ValueError(f"unsupported opcode: {op}")

    return program


@dataclass(frozen=True)
class ArchState:
    regs: Tuple[int, ...]
    dmem: Dict[int, int]
    instructions: int


def run_single_cycle_ref(
    program: Sequence[Instruction],
    init_mem: Optional[Dict[int, int]] = None,
    max_steps: int = 100_000,
) -> ArchState:
    """Golden single-cycle RV32I interpreter for architectural equivalence."""
    regs = [0] * 32
    dmem = {k: u32(v) for k, v in (init_mem or {}).items()}
    pc = 0
    end_pc = len(program) * 4
    steps = 0

    while 0 <= pc < end_pc:
        if steps >= max_steps:
            raise RuntimeError("single-cycle reference exceeded max_steps")
        inst = program[pc // 4]
        next_pc = pc + 4

        if inst.op == "ADD":
            val = u32(regs[inst.rs1] + regs[inst.rs2])
            if inst.rd != 0:
                regs[inst.rd] = val
        elif inst.op == "SUB":
            val = u32(regs[inst.rs1] - regs[inst.rs2])
            if inst.rd != 0:
                regs[inst.rd] = val
        elif inst.op == "ADDI":
            val = u32(regs[inst.rs1] + inst.imm)
            if inst.rd != 0:
                regs[inst.rd] = val
        elif inst.op == "LW":
            addr = u32(regs[inst.rs1] + inst.imm)
            if inst.rd != 0:
                regs[inst.rd] = dmem.get(addr, 0)
        elif inst.op == "SW":
            addr = u32(regs[inst.rs1] + inst.imm)
            dmem[addr] = regs[inst.rs2]
        elif inst.op == "BEQ":
            if regs[inst.rs1] == regs[inst.rs2]:
                next_pc = u32(pc + inst.imm)
        elif inst.op == "JAL":
            if inst.rd != 0:
                regs[inst.rd] = u32(pc + 4)
            next_pc = u32(pc + inst.imm)
        else:
            raise ValueError(f"unsupported opcode: {inst.op}")

        regs[0] = 0
        pc = next_pc
        steps += 1

    return ArchState(regs=tuple(regs), dmem=dmem, instructions=steps)


@dataclass(frozen=True)
class PipelineConfig:
    name: str
    enable_alu_forwarding: bool = False
    enable_load_forwarding: bool = False
    branch_predictor: str = "static_nt"  # "static_nt" or "bht_2bit"
    bht_size: int = 64


CONFIG_STALL_ONLY = PipelineConfig(
    name="1_stall_only",
    enable_alu_forwarding=False,
    enable_load_forwarding=False,
    branch_predictor="static_nt",
)
CONFIG_ALU_FORWARD = PipelineConfig(
    name="2_alu_forwarding",
    enable_alu_forwarding=True,
    enable_load_forwarding=False,
    branch_predictor="static_nt",
)
CONFIG_LOAD_USE_INTERLOCK = PipelineConfig(
    name="3_load_use_interlock",
    enable_alu_forwarding=True,
    enable_load_forwarding=True,
    branch_predictor="static_nt",
)
CONFIG_BHT_2BIT = PipelineConfig(
    name="4_bht_2bit",
    enable_alu_forwarding=True,
    enable_load_forwarding=True,
    branch_predictor="bht_2bit",
)

ALL_CONFIGS: Tuple[PipelineConfig, ...] = (
    CONFIG_STALL_ONLY,
    CONFIG_ALU_FORWARD,
    CONFIG_LOAD_USE_INTERLOCK,
    CONFIG_BHT_2BIT,
)


@dataclass
class IFIDReg:
    valid: bool = False
    pc: int = 0
    inst: Optional[Instruction] = None
    pred_taken: bool = False
    pred_target: int = 0


@dataclass
class IDEXReg:
    valid: bool = False
    pc: int = 0
    inst: Optional[Instruction] = None
    val1: int = 0
    val2: int = 0
    pred_taken: bool = False
    pred_target: int = 0


@dataclass
class EXMEMReg:
    valid: bool = False
    pc: int = 0
    inst: Optional[Instruction] = None
    alu_result: int = 0
    store_val: int = 0


@dataclass
class MEMWBReg:
    valid: bool = False
    pc: int = 0
    inst: Optional[Instruction] = None
    write_val: int = 0


@dataclass
class SimMetrics:
    config_name: str
    cycles: int = 0
    retired: int = 0
    data_stall_cycles: int = 0
    load_use_stalls: int = 0
    fwd_ex_to_ex: int = 0
    fwd_mem_to_ex: int = 0
    branches_executed: int = 0
    jumps_executed: int = 0
    branch_mispredictions: int = 0
    flush_bubbles: int = 0

    @property
    def cpi(self) -> float:
        return self.cycles / self.retired if self.retired else 0.0

    @property
    def branch_accuracy(self) -> float:
        total_cf = self.branches_executed + self.jumps_executed
        if total_cf == 0:
            return 1.0
        return (total_cf - self.branch_mispredictions) / total_cf


class TwoBitPredictor:
    """Direct-mapped 2-bit saturating counter BHT + BTB."""

    def __init__(self, size: int = 64) -> None:
        self.size = size
        self.mask = size - 1
        # 0: SNT, 1: WNT (initial), 2: WT, 3: ST
        self.bht: List[int] = [1] * size
        # pc -> (target_pc, is_unconditional)
        self.btb: Dict[int, Tuple[int, bool]] = {}

    def _idx(self, pc: int) -> int:
        return (pc >> 2) & self.mask

    def predict(self, pc: int) -> Tuple[bool, int]:
        entry = self.btb.get(pc)
        if entry is None:
            return False, pc + 4
        target, is_uncond = entry
        if is_uncond:
            return True, target
        taken = self.bht[self._idx(pc)] >= 2
        return (True, target) if taken else (False, pc + 4)

    def update(self, pc: int, target: int, actual_taken: bool, is_uncond: bool) -> None:
        if actual_taken or is_uncond:
            self.btb[pc] = (target, is_uncond)
        if not is_uncond:
            idx = self._idx(pc)
            if actual_taken:
                self.bht[idx] = min(3, self.bht[idx] + 1)
            else:
                self.bht[idx] = max(0, self.bht[idx] - 1)


@dataclass
class SimResult:
    state: ArchState
    metrics: SimMetrics
    trace: List[Dict[str, str]] = field(default_factory=list)


class FiveStagePipeline:
    """Cycle-accurate 5-stage RV32I pipeline simulator."""

    def __init__(
        self,
        program: Sequence[Instruction],
        config: PipelineConfig,
        init_mem: Optional[Dict[int, int]] = None,
        record_trace: bool = False,
    ) -> None:
        self.program = list(program)
        self.end_pc = len(self.program) * 4
        self.config = config
        self.regs = [0] * 32
        self.dmem: Dict[int, int] = {k: u32(v) for k, v in (init_mem or {}).items()}
        self.pc = 0
        self.if_id = IFIDReg()
        self.id_ex = IDEXReg()
        self.ex_mem = EXMEMReg()
        self.mem_wb = MEMWBReg()
        self.predictor = (
            TwoBitPredictor(config.bht_size)
            if config.branch_predictor == "bht_2bit"
            else None
        )
        self.metrics = SimMetrics(config_name=config.name)
        self.record_trace = record_trace
        self.trace: List[Dict[str, str]] = []

    def _detect_data_hazard(self) -> Tuple[bool, bool]:
        """Return (stall, is_load_use) for the instruction currently in ID."""
        if not self.if_id.valid or self.if_id.inst is None:
            return False, False
        srcs = self.if_id.inst.src_regs
        if not srcs:
            return False, False

        ex_inst = self.id_ex.inst if self.id_ex.valid else None
        mem_inst = self.ex_mem.inst if self.ex_mem.valid else None

        ex_hit = ex_inst is not None and ex_inst.reg_write and ex_inst.rd in srcs
        mem_hit = mem_inst is not None and mem_inst.reg_write and mem_inst.rd in srcs

        if not self.config.enable_alu_forwarding:
            # Milestone 1: stall on any RAW dependency in EX or MEM.
            if ex_hit:
                return True, ex_inst.mem_read
            if mem_hit:
                return True, mem_inst.mem_read
            return False, False

        if not self.config.enable_load_forwarding:
            # Milestone 2: ALU results forward, LW still stalls until WB.
            if ex_hit and ex_inst.mem_read:
                return True, True
            if mem_hit and mem_inst.mem_read:
                return True, True
            return False, False

        # Milestones 3 & 4: full forwarding + 1-cycle load-use interlock.
        if ex_hit and ex_inst.mem_read:
            return True, True
        return False, False

    def _forward_operand(self, reg_idx: int, id_val: int) -> int:
        """Resolve EX operand via EX/MEM -> EX or MEM/WB -> EX forwarding."""
        if reg_idx == 0 or not self.config.enable_alu_forwarding:
            return id_val

        # Priority 1: EX/MEM -> EX (most recent ALU result)
        if (
            self.ex_mem.valid
            and self.ex_mem.inst is not None
            and self.ex_mem.inst.reg_write
            and not self.ex_mem.inst.mem_read
            and self.ex_mem.inst.rd == reg_idx
        ):
            self.metrics.fwd_ex_to_ex += 1
            return self.ex_mem.alu_result

        # Priority 2: MEM/WB -> EX (ALU result, plus LW data when enabled)
        if (
            self.mem_wb.valid
            and self.mem_wb.inst is not None
            and self.mem_wb.inst.reg_write
            and self.mem_wb.inst.rd == reg_idx
        ):
            if not self.mem_wb.inst.mem_read or self.config.enable_load_forwarding:
                self.metrics.fwd_mem_to_ex += 1
                return self.mem_wb.write_val

        return id_val

    def step(self) -> bool:
        """Advance pipeline by one clock cycle. Returns True when finished."""
        if self.record_trace:
            self.trace.append(
                {
                    "cycle": str(self.metrics.cycles + 1),
                    "IF": self.program[self.pc // 4].short()
                    if 0 <= self.pc < self.end_pc
                    else "---",
                    "ID": self.if_id.inst.short() if self.if_id.valid and self.if_id.inst else "---",
                    "EX": self.id_ex.inst.short() if self.id_ex.valid and self.id_ex.inst else "---",
                    "MEM": self.ex_mem.inst.short() if self.ex_mem.valid and self.ex_mem.inst else "---",
                    "WB": self.mem_wb.inst.short() if self.mem_wb.valid and self.mem_wb.inst else "---",
                }
            )

        # 1. WB stage (writes in first half of cycle, visible to ID in same cycle)
        if self.mem_wb.valid and self.mem_wb.inst is not None:
            self.metrics.retired += 1
            if self.mem_wb.inst.reg_write:
                self.regs[self.mem_wb.inst.rd] = u32(self.mem_wb.write_val)
            self.regs[0] = 0

        # 2. MEM stage
        next_mem_wb = MEMWBReg()
        if self.ex_mem.valid and self.ex_mem.inst is not None:
            inst = self.ex_mem.inst
            if inst.mem_read:
                write_val = self.dmem.get(self.ex_mem.alu_result, 0)
            elif inst.mem_write:
                self.dmem[self.ex_mem.alu_result] = u32(self.ex_mem.store_val)
                write_val = 0
            else:
                write_val = self.ex_mem.alu_result
            next_mem_wb = MEMWBReg(
                valid=True,
                pc=self.ex_mem.pc,
                inst=inst,
                write_val=u32(write_val),
            )

        # 3. EX stage (forwarding, ALU execution, and control-flow resolution)
        next_ex_mem = EXMEMReg()
        branch_mispredict = False
        branch_redirect_pc = 0

        if self.id_ex.valid and self.id_ex.inst is not None:
            inst = self.id_ex.inst
            v1 = (
                self._forward_operand(inst.rs1, self.id_ex.val1)
                if inst.op in ("ADD", "SUB", "ADDI", "LW", "SW", "BEQ")
                else 0
            )
            v2 = (
                self._forward_operand(inst.rs2, self.id_ex.val2)
                if inst.op in ("ADD", "SUB", "SW", "BEQ")
                else 0
            )

            alu_res = 0
            store_val = 0
            if inst.op == "ADD":
                alu_res = u32(v1 + v2)
            elif inst.op == "SUB":
                alu_res = u32(v1 - v2)
            elif inst.op == "ADDI":
                alu_res = u32(v1 + inst.imm)
            elif inst.op == "LW":
                alu_res = u32(v1 + inst.imm)
            elif inst.op == "SW":
                alu_res = u32(v1 + inst.imm)
                store_val = v2
            elif inst.op == "BEQ":
                self.metrics.branches_executed += 1
                actual_taken = v1 == v2
                target = u32(self.id_ex.pc + inst.imm)
                actual_next = target if actual_taken else self.id_ex.pc + 4
                if self.predictor is not None:
                    self.predictor.update(
                        self.id_ex.pc, target, actual_taken, is_uncond=False
                    )
                if (self.id_ex.pred_taken != actual_taken) or (
                    actual_taken and self.id_ex.pred_target != target
                ):
                    branch_mispredict = True
                    branch_redirect_pc = actual_next
                    self.metrics.branch_mispredictions += 1
            elif inst.op == "JAL":
                self.metrics.jumps_executed += 1
                alu_res = u32(self.id_ex.pc + 4)
                target = u32(self.id_ex.pc + inst.imm)
                if self.predictor is not None:
                    self.predictor.update(
                        self.id_ex.pc, target, actual_taken=True, is_uncond=True
                    )
                if (not self.id_ex.pred_taken) or (self.id_ex.pred_target != target):
                    branch_mispredict = True
                    branch_redirect_pc = target
                    self.metrics.branch_mispredictions += 1

            next_ex_mem = EXMEMReg(
                valid=True,
                pc=self.id_ex.pc,
                inst=inst,
                alu_result=alu_res,
                store_val=store_val,
            )

        # 4. Hazard Detection, ID stage, and IF stage
        if branch_mispredict:
            # Flush wrong-path instructions in IF/ID and ID/EX (2-cycle penalty)
            self.metrics.flush_bubbles += 2
            next_id_ex = IDEXReg()
            next_if_id = IFIDReg()
            next_pc = branch_redirect_pc
        else:
            stall, is_load_use = self._detect_data_hazard()
            if stall:
                self.metrics.data_stall_cycles += 1
                if is_load_use:
                    self.metrics.load_use_stalls += 1
                next_id_ex = IDEXReg()
                next_if_id = self.if_id
                next_pc = self.pc
            else:
                # ID stage reads updated register file
                if self.if_id.valid and self.if_id.inst is not None:
                    inst = self.if_id.inst
                    next_id_ex = IDEXReg(
                        valid=True,
                        pc=self.if_id.pc,
                        inst=inst,
                        val1=self.regs[inst.rs1],
                        val2=self.regs[inst.rs2],
                        pred_taken=self.if_id.pred_taken,
                        pred_target=self.if_id.pred_target,
                    )
                else:
                    next_id_ex = IDEXReg()

                # IF stage fetches next instruction
                if 0 <= self.pc < self.end_pc:
                    fetched = self.program[self.pc // 4]
                    if self.predictor is not None:
                        pred_taken, pred_target = self.predictor.predict(self.pc)
                    else:
                        pred_taken, pred_target = False, self.pc + 4
                    next_if_id = IFIDReg(
                        valid=True,
                        pc=self.pc,
                        inst=fetched,
                        pred_taken=pred_taken,
                        pred_target=pred_target,
                    )
                    next_pc = pred_target if pred_taken else self.pc + 4
                else:
                    next_if_id = IFIDReg()
                    next_pc = self.pc

        # 5. Latch pipeline registers on rising clock edge
        self.mem_wb = next_mem_wb
        self.ex_mem = next_ex_mem
        self.id_ex = next_id_ex
        self.if_id = next_if_id
        self.pc = next_pc
        self.metrics.cycles += 1

        pipeline_empty = not (
            self.if_id.valid or self.id_ex.valid or self.ex_mem.valid or self.mem_wb.valid
        )
        return pipeline_empty and not (0 <= self.pc < self.end_pc)

    def run(self, max_cycles: int = 200_000) -> SimResult:
        while self.metrics.cycles < max_cycles:
            if self.step():
                return SimResult(
                    state=ArchState(
                        regs=tuple(self.regs),
                        dmem=dict(self.dmem),
                        instructions=self.metrics.retired,
                    ),
                    metrics=self.metrics,
                    trace=self.trace,
                )
        raise RuntimeError(f"pipeline exceeded max_cycles={max_cycles}")


# ---------------------------------------------------------------------------
# Realistic RV32I Benchmark Workloads
# ---------------------------------------------------------------------------


def build_array_sum_workload(n: int = 32) -> Tuple[List[Instruction], Dict[int, int]]:
    """Workload 1: Array summation loop with ALU RAW, load-use, and loop control."""
    src = f"""
        ADDI x1, x0, 0
        ADDI x2, x0, {n * 4}
        ADDI x3, x0, 0
        ADDI x5, x0, 0
    loop:
        BEQ  x1, x2, done
        LW   x4, 0(x1)
        ADD  x3, x3, x4
        ADD  x5, x5, x3
        ADDI x1, x1, 4
        JAL  x0, loop
    done:
        SW   x3, 256(x0)
        SW   x5, 260(x0)
    """
    init_mem = {i * 4: (i + 1) * 3 for i in range(n)}
    return assemble(src), init_mem


def build_load_use_chain_workload(nodes: int = 20) -> Tuple[List[Instruction], Dict[int, int]]:
    """Workload 2: Linked-list pointer chasing + double-indirection load-use chain."""
    src = """
        ADDI x1, x0, 100
        ADDI x2, x0, 0
        ADDI x3, x0, 0
    chase:
        BEQ  x1, x0, end
        LW   x4, 0(x1)
        LW   x5, 0(x4)
        ADD  x2, x2, x5
        LW   x1, 4(x1)
        ADDI x3, x3, 1
        JAL  x0, chase
    end:
        SW   x2, 512(x0)
        SW   x3, 516(x0)
    """
    init_mem: Dict[int, int] = {}
    for i in range(nodes):
        node_addr = 100 + i * 8
        val_addr = 600 + i * 4
        next_addr = 100 + (i + 1) * 8 if i + 1 < nodes else 0
        init_mem[node_addr] = val_addr
        init_mem[node_addr + 4] = next_addr
        init_mem[val_addr] = (i + 1) * 5
    return assemble(src), init_mem


def build_branch_filter_workload(n: int = 32) -> Tuple[List[Instruction], Dict[int, int]]:
    """Workload 3: Branch-heavy tag filter (87.5% taken hot branch with rare outliers)."""
    src = f"""
        ADDI x1, x0, 0
        ADDI x2, x0, {n * 4}
        ADDI x3, x0, 0
        ADDI x4, x0, 1
        ADDI x6, x0, 0
    loop:
        BEQ  x1, x2, done
        LW   x5, 0(x1)
        ADDI x1, x1, 4
        BEQ  x5, x4, is_one
        ADDI x6, x6, 1
        JAL  x0, loop
    is_one:
        ADDI x3, x3, 1
        JAL  x0, loop
    done:
        SW   x3, 256(x0)
        SW   x6, 260(x0)
    """
    # 7 hot tags (1) followed by 1 cold outlier (0), repeated across n elements
    init_mem = {i * 4: (0 if (i + 1) % 8 == 0 else 1) for i in range(n)}
    return assemble(src), init_mem


WORKLOADS = {
    "array_sum": build_array_sum_workload,
    "load_use_chain": build_load_use_chain_workload,
    "branch_filter": build_branch_filter_workload,
}


def run_benchmark_suite() -> Dict[str, Dict[str, SimMetrics]]:
    """Execute all workloads across all 4 progressive configurations."""
    summary: Dict[str, Dict[str, SimMetrics]] = {}
    for wl_name, builder in WORKLOADS.items():
        prog, init_mem = builder()
        summary[wl_name] = {}
        for cfg in ALL_CONFIGS:
            res = FiveStagePipeline(prog, cfg, init_mem=init_mem).run()
            summary[wl_name][cfg.name] = res.metrics
    return summary


if __name__ == "__main__":
    results = run_benchmark_suite()
    header = (
        f"{'Workload':<16} {'Config':<22} {'Inst':>5} {'Cycles':>6} "
        f"{'CPI':>6} {'Stall':>5} {'LUStl':>5} {'FwdEX':>5} {'FwdMM':>5} "
        f"{'Misp':>4} {'Flush':>5} {'BAcc':>7}"
    )
    print(header)
    print("-" * len(header))
    for wl_name, cfg_map in results.items():
        for cfg_name, m in cfg_map.items():
            print(
                f"{wl_name:<16} {cfg_name:<22} {m.retired:>5} {m.cycles:>6} "
                f"{m.cpi:>6.3f} {m.data_stall_cycles:>5} {m.load_use_stalls:>5} "
                f"{m.fwd_ex_to_ex:>5} {m.fwd_mem_to_ex:>5} "
                f"{m.branch_mispredictions:>4} {m.flush_bubbles:>5} "
                f"{m.branch_accuracy * 100:>6.1f}%"
            )
