// load/store 队列：sw 的地址和数据先放进 store 队列，lw 在发射之前不必等更老的 sw 提交，
// 只要它们的地址都已知，就可以从队列里把数据直接前递给 lw，或者放心地去读内存。
#include "core.h"

enum { NPHYS = 64, IQSIZE = 16, ROBSIZE = 32, NCKPT = 4, SQSIZE = 8 };
static uint32_t prf[NPHYS];  // 物理寄存器堆
static int ready[NPHYS];  // 物理寄存器里的值是否已经（或即将）算出
static int rat[32];  // 重命名表：推测状态，反映最新重命名的那条指令
static int arat[32];  // 提交时的重命名表：只在指令提交时更新，是程序员看到的状态
static int freelist[NPHYS], fl_head, fl_tail, fl_n;  // 空闲表，先进先出

typedef struct {  // 重排序缓冲的一个表项，每条在途的指令一项
  Uop u;
  int pd, pold;  // 新分配的物理寄存器，以及它覆盖掉的旧映射
  int done;      // 执行完毕，结果已经写回
  int ck;        // 对 beq 来说，它占用的检查点编号
  int ps1;       // 对 csrrw 来说，源寄存器所在的物理寄存器
  int sq;        // 对 sw 来说，它在 store 队列里的位置
} RobEntry;
// valid 表示地址与数据都已算出
typedef struct { long seq; int valid; uint32_t addr, data; } SQEntry;
static SQEntry sq[SQSIZE];  // store 队列：循环队列，按程序顺序排列，提交时才写内存
static int sq_head, sq_n;

static uint32_t mepc, mcause, mtvec;  // 控制状态寄存器，只在提交时被改写
static RobEntry rob[ROBSIZE];         // 循环队列：rob_head 是最老的一条，新指令从队尾进入
static int rob_head, rob_n;

typedef struct {  // 检查点：beq 刚重命名完的时刻，重命名表和空闲表的状态
  int used;
  long seq;  // 保存它的那条 beq 的编号
  int rat[32];
  int fl_head;  // 空闲表的队头位置，恢复后从这里重新分配
} Ckpt;
static Ckpt ck[NCKPT];

typedef struct { Uop u; int ps1, ps2, pd, r1, r2, rob; } IQEntry;
typedef struct { Uop u; int ps1, ps2, pd, rob, t0; uint32_t b, addr, res; } Flight;
static IQEntry iq[IQSIZE];
static int niq;
static Flight fl[32];
static int nfl;
typedef struct { int tag, at; long seq; } Wake;
static Wake wq[32];
static int nwq;

static void init(void) {
  for (int i = 0; i < 32; i++) { rat[i] = arat[i] = i; ready[i] = 1; }
  for (int p = 32; p < NPHYS; p++) freelist[fl_tail++] = p;
  fl_n = NPHYS - 32;
}

static void release(int p) {
  freelist[fl_tail] = p;
  fl_tail = (fl_tail + 1) % NPHYS;
  fl_n++;
}

// 重命名一条指令，同时在重排序缓冲的队尾给它分配一项。
static void rename_inst(const Uop *u) {
  RobEntry *r = &rob[(rob_head + rob_n) % ROBSIZE];
  IQEntry e = { .u = *u, .ps1 = rat[u->rs1], .ps2 = rat[u->rs2], .rob = r - rob };
  *r = (RobEntry){ .u = *u };
  if (u->rd) {
    r->pold = rat[u->rd];  // 记下被覆盖的旧映射，提交时才能回收它
    e.pd = r->pd = freelist[fl_head]; fl_head = (fl_head + 1) % NPHYS; fl_n--;
    ready[e.pd] = 0;
    rat[u->rd] = e.pd;
  }
  e.r1 = ready[e.ps1]; e.r2 = ready[e.ps2];
  if (u->kind >= CSR) {  // 异常与 CSR 类指令不进发射队列，直接在队头处理
    r->done = u->kind != CSR; r->ps1 = e.ps1;
  } else iq[niq++] = e;
  if (u->kind == SW) {  // 在 store 队列的队尾占一个位置
    r->sq = (sq_head + sq_n++) % SQSIZE;
    sq[r->sq] = (SQEntry){ .seq = u->seq };
  }
  if (u->kind == BEQ) {  // 保存检查点
    for (int k = 0; k < NCKPT; k++) if (!ck[k].used) {
      r->ck = k;
      ck[k] = (Ckpt){ .used = 1, .seq = u->seq, .fl_head = fl_head };
      memcpy(ck[k].rat, rat, sizeof rat);
      break;
    }
  }
  rob_n++;
}

static void wakeup(int tag) {
  ready[tag] = 1;
  for (int i = 0; i < niq; i++) {
    if (iq[i].ps1 == tag) iq[i].r1 = 1;
    if (iq[i].ps2 == tag) iq[i].r2 = 1;
  }
}

static int free_ckpt(void) {
  for (int k = 0; k < NCKPT; k++) if (!ck[k].used) return 1;
  return 0;
}

// 冲刷全部尚未提交的指令，把重命名表恢复成提交时的状态，并让取指从 newpc 重新开始。
static void flush_all(uint32_t newpc) {
  for (int i = 0; i < rob_n; i++) mark(rob[(rob_head + i) % ROBSIZE].u.seq, '#');
  for (int i = 0; i < fqn; i++) mark(fq[i].seq, '#');
  rob_n = niq = nfl = nwq = fqn = sq_n = 0;
  memset(ck, 0, sizeof ck);
  memcpy(rat, arat, sizeof rat);
  int used[NPHYS] = { 0 };  // 没有被提交状态引用的物理寄存器都回到空闲表
  for (int r = 0; r < 32; r++) used[arat[r]] = 1;
  fl_head = fl_tail = fl_n = 0;
  for (int p = 0; p < NPHYS; p++) if (!used[p]) { freelist[fl_tail++] = p; fl_n++; }
  pc = newpc; no_fetch = 1;
}

// 下标为 idx 的 beq 预测错误：恢复它的检查点，丢弃更年轻的所有指令，并从 newpc 重新取指。
static void recover(int idx, uint32_t newpc) {
  RobEntry *b = &rob[idx];
  long seq = b->u.seq;
  memcpy(rat, ck[b->ck].rat, sizeof rat);
  // 检查点之后分配出去的物理寄存器全部回到空闲表
  fl_n += (fl_head - ck[b->ck].fl_head + NPHYS) % NPHYS;
  fl_head = ck[b->ck].fl_head;
  // 重排序缓冲里只留下到这条 beq 为止的表项
  int keep = (idx - rob_head + ROBSIZE) % ROBSIZE + 1;
  for (int i = keep; i < rob_n; i++) mark(rob[(rob_head + i) % ROBSIZE].u.seq, '#');
  rob_n = keep;
  for (int i = 0; i < niq; ) if (iq[i].u.seq > seq) iq[i] = iq[--niq]; else i++;
  for (int i = 0; i < nfl; ) if (fl[i].u.seq > seq) fl[i] = fl[--nfl]; else i++;
  for (int i = 0; i < nwq; ) if (wq[i].seq > seq) wq[i] = wq[--nwq]; else i++;
  for (int k = 0; k < NCKPT; k++) if (ck[k].used && ck[k].seq > seq) ck[k].used = 0;
  // 年轻的 sw 退出队列
  while (sq_n > 0 && sq[(sq_head + sq_n - 1) % SQSIZE].seq > seq) sq_n--;
  for (int i = 0; i < fqn; i++) mark(fq[i].seq, '#');
  fqn = 0; pc = newpc; no_fetch = 1;
}

// store 队列里比 seq 更老的 sw，地址是否都已经算出。
static int older_stores_known(long seq) {
  for (int i = 0; i < sq_n; i++) {
    const SQEntry *e = &sq[(sq_head + i) % SQSIZE];
    if (e->seq < seq && !e->valid) return 0;
  }
  return 1;
}

// 在比 seq 更老的 sw 中，找最年轻的、写同一个字的那一条，把它的数据前递出来。
static int forward(long seq, uint32_t addr, uint32_t *data) {
  for (int i = sq_n - 1; i >= 0; i--) {
    const SQEntry *e = &sq[(sq_head + i) % SQSIZE];
    if (e->seq < seq && e->addr / 4 % 1024 == addr / 4 % 1024) {
      *data = e->data;
      return 1;
    }
  }
  return 0;
}

void step(void) {
  cycle++;
  if (cycle == 1) init();

  // 提交：从队头开始，已经写回的指令按程序顺序离开，最多两条
  for (int n = 0; n < WIDTH && rob_n > 0; n++) {
    RobEntry *r = &rob[rob_head];
    if (!r->done && r->u.kind != CSR) break;
    if (r->u.kind == TRAP) {  // 异常指令到了队头：先前的指令都已提交，它后面的全部作废
      mepc = r->u.pc; mcause = r->u.cause;
      flush_all(mtvec);
      mark(r->u.seq, 'E');
      break;
    }
    // csrrw 在这里执行：更早的指令都已提交，所以它的源寄存器一定已经算出
    if (r->u.kind == CSR) {
      uint32_t *c = r->u.imm == 0x305 ? &mtvec : r->u.imm == 0x341 ? &mepc : &mcause;
      uint32_t old = *c;
      *c = prf[r->ps1];
      if (r->u.rd) { prf[r->pd] = old; wakeup(r->pd); }
    }
    if (r->u.kind == SW) {  // 内存只在提交时才被改写，队头的 sw 一定是最老的
      DMEM(sq[sq_head].addr) = sq[sq_head].data;
      sq_head = (sq_head + 1) % SQSIZE; sq_n--;
    }
    if (r->u.rd) { arat[r->u.rd] = r->pd; release(r->pold); }
    mark(r->u.seq, 'C'); retired++;
    rob_head = (rob_head + 1) % ROBSIZE; rob_n--;
    // mret 返回 mepc，后面顺序取来的指令作废
    if (r->u.kind == MRET) { flush_all(mepc); break; }
  }

  // 写回
  for (int i = 0; i < nfl; ) {
    Flight *f = &fl[i];
    if (cycle <= f->t0 + f->u.lat) { i++; continue; }
    if (f->u.rd) prf[f->pd] = f->res;
    rob[f->rob].done = 1;
    mark(f->u.seq, 'W');
    fl[i] = fl[--nfl];
  }

  // 执行：beq 在这里发现预测错误，立刻恢复
  int bad = -1; uint32_t newpc = 0; long bad_seq = 0;
  for (int i = 0; i < nfl; i++) {
    Flight *f = &fl[i]; const Uop *u = &f->u; RobEntry *r = &rob[f->rob];
    mark(u->seq, 'X');
    if (cycle != f->t0 + 1) continue;
    uint32_t a = prf[f->ps1], b = prf[f->ps2];
    f->addr = a + u->imm;
    f->res = result(u, a, b);
    // 先查 store 队列，查不到才读内存
    if (u->kind == LW && !forward(u->seq, f->addr, &f->res)) f->res = DMEM(f->addr);
    if (u->kind == SW) sq[r->sq] = (SQEntry){ u->seq, 1, f->addr, b };
    if (u->kind == BEQ) {
      // 若有多条预测错误的 beq，处理最老的一条
      if ((a == b) != u->pred && (bad < 0 || u->seq < bad_seq)) {
        bad = f->rob; bad_seq = u->seq; newpc = a == b ? u->pc + u->imm : u->pc + 4;
      }
    }
  }
  if (bad >= 0) recover(bad, newpc);
  for (int i = 0; i < nfl; i++) {  // 刚执行的 beq 不再需要检查点
    Flight *f = &fl[i];
    if (f->u.kind == BEQ && cycle == f->t0 + 1) ck[rob[f->rob].ck].used = 0;
  }

  // 选择
  int nmem = 0, nmul = 0, issued = 0;
  for (int i = 0; i < niq && issued < WIDTH; ) {
    IQEntry *e = &iq[i]; const Uop *u = &e->u;
    int ok = e->r1 && e->r2
          && !(is_mem(u) && nmem)
          // lw 要等更老的 sw 的地址都已算出
          && !(u->kind == LW && !older_stores_known(u->seq))
          && !(u->kind == MUL && nmul);
    if (!ok) { i++; continue; }
    nmem += is_mem(u); nmul += u->kind == MUL;
    wq[nwq++] = (Wake){ e->pd, cycle + u->lat - 1, u->seq };
    fl[nfl++] = (Flight){ .u = e->u, .ps1 = e->ps1, .ps2 = e->ps2, .pd = e->pd,
                          .rob = e->rob, .t0 = cycle };
    mark(u->seq, 'I');
    memmove(iq + i, iq + i + 1, (--niq - i) * sizeof iq[0]);
    issued++;
  }

  // 重命名
  for (int n = 0; n < WIDTH && fqn > 0 && niq < IQSIZE && rob_n < ROBSIZE; n++) {
    if (fq[0].rd && fl_n == 0) break;
    if (fq[0].kind == BEQ && !free_ckpt()) break;   // 没有空闲的检查点
    if (fq[0].kind == SW && sq_n == SQSIZE) break;  // store 队列满
    rename_inst(&fq[0]);
    mark(fq[0].seq, 'R');
    memmove(fq, fq + 1, --fqn * sizeof fq[0]);
  }

  // 广播
  for (int i = 0; i < nwq; ) {
    if (wq[i].at != cycle) { i++; continue; }
    if (wq[i].tag) wakeup(wq[i].tag);
    wq[i] = wq[--nwq];
  }

  fetch();
}

int halted(void) { return rob_n == 0 && fqn == 0 && pc >= prog_end; }
uint32_t reg(int r) { return prf[arat[r]]; }
