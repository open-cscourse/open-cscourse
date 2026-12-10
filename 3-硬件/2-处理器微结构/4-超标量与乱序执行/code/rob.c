// 重排序缓冲：指令乱序执行，但按程序顺序提交。有了它，物理寄存器可以回收，
// 取指可以越过分支继续，分支预测错误时在分支提交的时刻整个冲刷。
#include "core.h"

enum { NPHYS = 64, IQSIZE = 16, ROBSIZE = 32 };
static uint32_t prf[NPHYS];  // 物理寄存器堆
static int ready[NPHYS];  // 物理寄存器里的值是否已经（或即将）算出
static int rat[32];  // 重命名表：推测状态，反映最新重命名的那条指令
static int arat[32];  // 提交时的重命名表：只在指令提交时更新，是程序员看到的状态
static int freelist[NPHYS], fl_head, fl_tail, fl_n;  // 空闲表，先进先出

typedef struct {  // 重排序缓冲的一个表项，每条在途的指令一项
  Uop u;
  int pd, pold;         // 新分配的物理寄存器，以及它覆盖掉的旧映射
  int done;             // 执行完毕，结果已经写回
  int wrong;            // 对 beq 来说，预测是否错误
  uint32_t next;        // 对 beq 来说，正确的下一条指令地址
  uint32_t addr, data;  // 对 sw 来说，要写的地址与数据，提交时才真正写内存
} RobEntry;
static RobEntry rob[ROBSIZE];  // 循环队列：rob_head 是最老的一条，新指令从队尾进入
static int rob_head, rob_n;

typedef struct { Uop u; int ps1, ps2, pd, r1, r2, rob; } IQEntry;
typedef struct { Uop u; int ps1, ps2, pd, rob, t0; uint32_t b, addr, res; } Flight;
static IQEntry iq[IQSIZE];
static int niq;
static Flight fl[32];
static int nfl;
typedef struct { int tag, at; } Wake;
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
  iq[niq++] = e;
  rob_n++;
}

static void wakeup(int tag) {
  ready[tag] = 1;
  for (int i = 0; i < niq; i++) {
    if (iq[i].ps1 == tag) iq[i].r1 = 1;
    if (iq[i].ps2 == tag) iq[i].r2 = 1;
  }
}

// 冲刷全部尚未提交的指令，把重命名表恢复成提交时的状态，并让取指从 newpc 重新开始。
static void flush_all(uint32_t newpc) {
  for (int i = 0; i < rob_n; i++) mark(rob[(rob_head + i) % ROBSIZE].u.seq, '#');
  for (int i = 0; i < fqn; i++) mark(fq[i].seq, '#');
  rob_n = niq = nfl = nwq = fqn = 0;
  memcpy(rat, arat, sizeof rat);
  int used[NPHYS] = { 0 };  // 没有被提交状态引用的物理寄存器都回到空闲表
  for (int r = 0; r < 32; r++) used[arat[r]] = 1;
  fl_head = fl_tail = fl_n = 0;
  for (int p = 0; p < NPHYS; p++) if (!used[p]) { freelist[fl_tail++] = p; fl_n++; }
  pc = newpc; no_fetch = 1;
}

// 重排序缓冲里，下标为 idx 的指令之前是否还有没有提交的 sw。
static int older_store(int idx) {
  for (int k = rob_head; k != idx; k = (k + 1) % ROBSIZE) if (rob[k].u.kind == SW) return 1;
  return 0;
}

void step(void) {
  cycle++;
  if (cycle == 1) init();

  // 提交：从队头开始，已经写回的指令按程序顺序离开，最多两条
  for (int n = 0; n < WIDTH && rob_n > 0 && rob[rob_head].done; n++) {
    RobEntry *r = &rob[rob_head];
    if (r->u.kind == SW) DMEM(r->addr) = r->data;  // 内存只在提交时才被改写
    if (r->u.rd) { arat[r->u.rd] = r->pd; release(r->pold); }
    mark(r->u.seq, 'C'); retired++;
    rob_head = (rob_head + 1) % ROBSIZE; rob_n--;
    if (r->wrong) { flush_all(r->next); break; }  // 分支预测错误：它后面的指令全部作废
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

  // 执行
  for (int i = 0; i < nfl; i++) {
    Flight *f = &fl[i]; const Uop *u = &f->u; RobEntry *r = &rob[f->rob];
    mark(u->seq, 'X');
    if (cycle != f->t0 + 1) continue;
    uint32_t a = prf[f->ps1], b = prf[f->ps2];
    f->addr = a + u->imm;
    f->res = u->kind == LW ? DMEM(f->addr) : result(u, a, b);
    if (u->kind == SW) { r->addr = f->addr; r->data = b; }
    if (u->kind == BEQ) {  // 只记录预测是否错误，到提交时再处理
      r->wrong = (a == b) != u->pred;
      r->next = a == b ? u->pc + u->imm : u->pc + 4;
    }
  }

  // 选择
  int nmem = 0, nmul = 0, issued = 0;
  for (int i = 0; i < niq && issued < WIDTH; ) {
    IQEntry *e = &iq[i]; const Uop *u = &e->u;
    int ok = e->r1 && e->r2
          && !(is_mem(u) && nmem)
          // lw 要等更老的 sw 都已经提交，才能确定读到的是新值
          && !(u->kind == LW && older_store(e->rob))
          && !(u->kind == MUL && nmul);
    if (!ok) { i++; continue; }
    nmem += is_mem(u); nmul += u->kind == MUL;
    wq[nwq++] = (Wake){ e->pd, cycle + u->lat - 1 };
    fl[nfl++] = (Flight){ .u = e->u, .ps1 = e->ps1, .ps2 = e->ps2, .pd = e->pd,
                          .rob = e->rob, .t0 = cycle };
    mark(u->seq, 'I');
    memmove(iq + i, iq + i + 1, (--niq - i) * sizeof iq[0]);
    issued++;
  }

  // 重命名
  for (int n = 0; n < WIDTH && fqn > 0 && niq < IQSIZE && rob_n < ROBSIZE; n++) {
    if (fq[0].rd && fl_n == 0) break;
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
