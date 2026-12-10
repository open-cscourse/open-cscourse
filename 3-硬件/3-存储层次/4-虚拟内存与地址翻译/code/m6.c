#include "machine.h"

enum { IMM_I, IMM_S, IMM_B, IMM_J };       // ImmSel
enum { WB_ALU, WB_MEM, WB_PC4 };           // WBSel
enum { ALU_ADD, ALU_FUNCT };               // ALUSel 选择固定做加法，或由 funct7 决定加减

typedef struct {                           // 一条微指令就是一组控制信号
  unsigned valid : 1, sys : 1,             // 标记合法指令和 SYSTEM 类指令
           immsel : 2, asel : 1, bsel : 1, alusel : 1,
           memrw : 1, regwen : 1, wbsel : 2, branch : 1, jump : 1;
} Ctrl;

static const Ctrl rom[128] = {             // 控制存储器，以 7 位操作码为地址
  //        valid、sys、immsel、asel、bsel、alusel、memrw、regwen、wbsel、branch、jump
  [0x33] = { 1, 0, IMM_I, 0, 0, ALU_FUNCT, 0, 1, WB_ALU, 0, 0 },  // add, sub
  [0x13] = { 1, 0, IMM_I, 0, 1, ALU_ADD,   0, 1, WB_ALU, 0, 0 },  // addi
  [0x03] = { 1, 0, IMM_I, 0, 1, ALU_ADD,   0, 1, WB_MEM, 0, 0 },  // lw
  [0x23] = { 1, 0, IMM_S, 0, 1, ALU_ADD,   1, 0, WB_ALU, 0, 0 },  // sw
  [0x63] = { 1, 0, IMM_B, 1, 1, ALU_ADD,   0, 0, WB_ALU, 1, 0 },  // beq
  [0x6f] = { 1, 0, IMM_J, 1, 1, ALU_ADD,   0, 1, WB_PC4, 0, 1 },  // jal
  [0x73] = { 1, 1, IMM_I, 0, 0, ALU_ADD,   0, 0, WB_ALU, 0, 0 },  // ecall, mret, csrrw
};

#define MSTATUS_SUM (1u << 18)             // mstatus 的 SUM 位：允许监管态访问用户页
uint32_t mepc, mcause, mtvec, mtval, mstatus;   // 控制状态寄存器（CSR），mtval 记录出错的地址
uint32_t satp;                             // 地址翻译寄存器：第 31 位 MODE，第 30 到 22 位 ASID，第 21 到 0 位根页表的物理页号

enum { PRIV_U, PRIV_S, PRIV_M = 3 };       // 特权级：用户态、监管态、机器态
static uint32_t priv = PRIV_M;             // 复位后处于机器态

enum { ACC_X, ACC_R, ACC_W };              // 访问的类型：取指、读、写
static const uint32_t ACCESS_FAULT[] = { 1, 5, 7 };   // 对应的访问异常编号
static const uint32_t PAGE_FAULT[] = { 12, 13, 15 };  // 对应的缺页异常编号
enum { PTE_V = 1, PTE_R = 2, PTE_W = 4, PTE_X = 8,       // 页表项的标志位
       PTE_U = 16, PTE_G = 32, PTE_A = 64, PTE_D = 128 };  // 物理页号在第 31 到 10 位

static void trap(uint32_t cause, uint32_t tval) {   // 进入异常时记下现场，跳到处理程序
  mepc = pc;
  mcause = cause;
  mtval = tval;
  mstatus = (mstatus & ~(3u << 11)) | priv << 11;   // mstatus.MPP 记下陷入之前的特权级
  priv = PRIV_M;                           // 异常总是由机器态处理
  pc = mtvec;
}

// 读一个页表项。物理地址不存在时报告访问异常；acc 和 va 是触发这次读取的访问类型与虚拟地址。
static int read_pte(uint64_t pa, int acc, uint32_t va, uint32_t *pte) {
  if (pa >= MEM_SIZE) { trap(ACCESS_FAULT[acc], va); return 0; }
  walk_reads++;
  *pte = mem[pa / 4];
  return 1;
}

// 沿两级页表查找虚拟地址对应的叶子页表项。成功时返回 1；失败时已经进入异常，返回 0。
static int walk(uint32_t va, int acc, uint32_t *leaf, int *leaf_level) {
  uint64_t table = (uint64_t)BITS(satp, 21, 0) << 12;   // 根页表的物理地址
  for (int level = 1; level >= 0; level--) {
    uint32_t pte, vpn = level ? BITS(va, 31, 22) : BITS(va, 21, 12);
    if (!read_pte(table + vpn * 4, acc, va, &pte)) return 0;
    if (!(pte & PTE_V) || (!(pte & PTE_R) && (pte & PTE_W))) break;   // 无效或保留的编码
    if (pte & (PTE_R | PTE_W | PTE_X)) {                 // R、W、X 不全为 0：这是叶子
      if (level == 1 && BITS(pte, 19, 10) != 0) break;   // 大页的物理地址必须按 4 MiB 对齐
      *leaf = pte;
      *leaf_level = level;                               // 叶子在第 1 级就是 4 MiB 的大页
      return 1;
    }
    table = (uint64_t)(pte >> 10) << 12;                 // 否则指向下一级页表
  }
  trap(PAGE_FAULT[acc], va);
  return 0;
}

// 检查叶子页表项是否允许当前特权级进行这次访问。
static int permitted(uint32_t pte, int acc) {
  int allowed = acc == ACC_X ? pte & PTE_X : acc == ACC_R ? pte & PTE_R : pte & PTE_W;
  if (!allowed) return 0;
  if (priv == PRIV_U && !(pte & PTE_U)) return 0;          // 用户态只能访问 U 页
  if (priv == PRIV_S && (pte & PTE_U) &&                   // 监管态不能执行 U 页里的代码，
      (acc == ACC_X || !(mstatus & MSTATUS_SUM))) return 0;   // 读写 U 页还要 SUM 位允许
  if (!(pte & PTE_A) || (acc == ACC_W && !(pte & PTE_D))) return 0;   // A、D 位交给软件维护
  return 1;
}

#define TLB_SIZE 8
typedef struct { int valid, level; uint32_t asid, vpn, pte; } TlbEntry;   // 一个表项缓存一次翻译的结果
static TlbEntry tlb[TLB_SIZE];             // 全相联的 TLB
static int tlb_victim;                     // 下一个被替换的表项，各项轮流被替换

// 把虚拟地址翻译成物理地址。成功时返回 1；失败时已经进入异常，返回 0。
static int translate(uint32_t va, int acc, uint64_t *pa) {
  if (priv == PRIV_M || !(satp >> 31)) { *pa = va; return 1; }   // 机器态或 MODE 为 0 时不翻译
  uint32_t asid = BITS(satp, 30, 22), vpn = va >> 12, pte;
  int level;
  TlbEntry *e = 0;
  for (int i = 0; i < TLB_SIZE; i++)       // 硬件中各表项同时比较，这里逐项检查
    if (tlb[i].valid && tlb[i].asid == asid &&
        ((tlb[i].vpn ^ vpn) >> (10 * tlb[i].level)) == 0) e = &tlb[i];   // 大页只比较第 1 级的虚拟页号
  if (e) {
    tlb_hits++;
    pte = e->pte;                          // 命中：不必访问页表
    level = e->level;
  } else {
    tlb_misses++;
    if (!walk(va, acc, &pte, &level)) return 0;    // 缺失：遍历页表
  }
  if (!permitted(pte, acc)) { trap(PAGE_FAULT[acc], va); return 0; }   // 权限检查对命中同样要做
  if (!e) {                                // 遍历成功且权限允许，才把结果填入 TLB
    tlb[tlb_victim] = (TlbEntry){ 1, level, asid, vpn, pte };
    tlb_victim = (tlb_victim + 1) % TLB_SIZE;
  }
  uint32_t offset = level ? BITS(va, 21, 0) : BITS(va, 11, 0);   // 大页的页内偏移有 22 位
  *pa = (uint64_t)(pte >> 10) << 12 | offset;
  return 1;
}

// sfence.vma：rs1 不为 x0 时只作废该虚拟页的表项，rs2 不为 x0 时只作废该 ASID 的表项。
static void sfence_vma(uint32_t rs1, uint32_t rs2) {
  for (int i = 0; i < TLB_SIZE; i++)
    if ((rs1 == 0 || ((tlb[i].vpn ^ x[rs1] >> 12) >> (10 * tlb[i].level)) == 0) &&
        (rs2 == 0 || tlb[i].asid == x[rs2]))
      tlb[i].valid = 0;
}

// 按虚拟地址访问内存中的一个字，取指、读和写都经由这里。
static int access_word(uint32_t va, int acc, uint32_t **w) {
  uint64_t pa;
  if (!translate(va, acc, &pa)) return 0;
  if (pa >= MEM_SIZE) { trap(ACCESS_FAULT[acc], va); return 0; }   // 物理地址不存在
  *w = &mem[pa / 4];
  return 1;
}
static int load_word(uint32_t va, int acc, uint32_t *v) {
  uint32_t *w;
  if (!access_word(va, acc, &w)) return 0;
  *v = *w;
  return 1;
}
static int store_word(uint32_t va, uint32_t v) {
  uint32_t *w;
  if (!access_word(va, ACC_W, &w)) return 0;
  *w = v;
  return 1;
}

static uint32_t *csr_ptr(uint32_t csr) {   // csrrw 要读写的 CSR
  switch (csr) {
  case 0x305: return &mtvec;
  case 0x341: return &mepc;
  case 0x342: return &mcause;
  case 0x343: return &mtval;
  case 0x300: return &mstatus;
  case 0x180: return &satp;
  default:    return 0;
  }
}

void step(void) {
  uint32_t inst;
  if (!load_word(pc, ACC_X, &inst)) return;          // 取指也要经过翻译
  Ctrl c = rom[BITS(inst, 6, 0)];          // 查控制存储器
  if (!c.valid) { trap(2, inst); return; } // 非法指令不改变任何其他状态
  if (c.sys) {                             // SYSTEM 类指令再按其余字段细分
    uint32_t rd = BITS(inst, 11, 7);
    uint32_t rs1 = BITS(inst, 19, 15);
    uint32_t csr = BITS(inst, 31, 20);
    uint32_t *r = csr_ptr(csr);
    if (inst == 0x00000073) trap(8 + priv, 0);         // ecall，编号 8、9、11 分别来自 U、S、M 态
    else if (inst == 0x30200073 && priv == PRIV_M) {   // mret 返回 mepc，并恢复 MPP 记录的特权级
      priv = BITS(mstatus, 12, 11);
      mstatus &= ~(3u << 11);
      pc = mepc;
    } else if (BITS(inst, 14, 12) == 1 && r && priv >= BITS(csr, 9, 8)) {   // csrrw 交换 CSR 与寄存器，要求特权级足够
      uint32_t old = *r;
      *r = x[rs1];
      if (rd != 0) x[rd] = old;
      pc = pc + 4;
    } else if (BITS(inst, 31, 25) == 0x09 && BITS(inst, 14, 0) == 0x73 && priv >= PRIV_S) {
      sfence_vma(rs1, BITS(inst, 24, 20));             // sfence.vma 作废 TLB 中的表项
      pc = pc + 4;
    } else trap(2, inst);
    return;
  }

  // 以下全是数据通路，只按 c 里的控制信号做选择
  uint32_t rd  = BITS(inst, 11, 7);
  uint32_t rs1 = BITS(inst, 19, 15);
  uint32_t rs2 = BITS(inst, 24, 20);
  uint32_t imm =
    c.immsel == IMM_I ? SEXT(BITS(inst, 31, 20), 12) :
    c.immsel == IMM_S ? SEXT(BITS(inst, 31, 25) << 5 | BITS(inst, 11, 7), 12) :
    c.immsel == IMM_B ? SEXT(BITS(inst, 31, 31) << 12 | BITS(inst, 7, 7) << 11 |
                             BITS(inst, 30, 25) << 5  | BITS(inst, 11, 8) << 1, 13) :
                        SEXT(BITS(inst, 31, 31) << 20 | BITS(inst, 19, 12) << 12 |
                             BITS(inst, 20, 20) << 11 | BITS(inst, 30, 21) << 1, 21);
  int breq = (x[rs1] == x[rs2]);
  uint32_t a = c.asel ? pc : x[rs1];
  uint32_t b = c.bsel ? imm : x[rs2];
  int sub = (c.alusel == ALU_FUNCT && BITS(inst, 30, 30));   // sub 的 funct7 是 0x20
  uint32_t alu = sub ? a - b : a + b;
  uint32_t rdata = 0;
  if (c.wbsel == WB_MEM && !load_word(alu, ACC_R, &rdata)) return;   // 只有 lw 读内存
  if (c.memrw && !store_word(alu, x[rs2])) return;                   // 只有 sw 写内存
  uint32_t wb = c.wbsel == WB_ALU ? alu : c.wbsel == WB_MEM ? rdata : pc + 4;
  if (c.regwen && rd != 0) x[rd] = wb;
  pc = (c.jump || (c.branch && breq)) ? alu : pc + 4;
}
