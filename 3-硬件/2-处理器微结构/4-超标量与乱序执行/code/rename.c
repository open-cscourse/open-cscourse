// 寄存器重命名加发射队列：用物理寄存器消除 WAR 和 WAW，指令只受 RAW 约束。
// 这一步还没有重排序缓冲，物理寄存器不能回收，所以只能运行不含分支的直线程序。
#include "core.h"

enum { NPHYS = 64, IQSIZE = 16 };
static uint32_t prf[NPHYS];  // 物理寄存器堆
static int ready[NPHYS];  // 物理寄存器里的值是否已经（或即将）算出
static int rat[32];  // 重命名表：每个逻辑寄存器当前对应哪个物理寄存器
static int freelist[NPHYS], fl_head, fl_tail, fl_n;  // 空闲表，先进先出

// r1、r2 表示两个源操作数是否就绪
typedef struct { Uop u; int ps1, ps2, pd, r1, r2; } IQEntry;
typedef struct { Uop u; int ps1, ps2, pd, t0; uint32_t b, addr, res; } Flight;

static IQEntry iq[IQSIZE];  // 发射队列，按程序顺序排列
static int niq;
static Flight fl[32];
static int nfl;
typedef struct { int tag, at; } Wake;  // 等待广播的唤醒信号：物理寄存器编号与广播的周期
static Wake wq[32];
static int nwq;

static void init(void) {
  for (int i = 0; i < 32; i++) { rat[i] = i; ready[i] = 1; }
  for (int p = 32; p < NPHYS; p++) freelist[fl_tail++] = p;
  fl_n = NPHYS - 32;
}

// 重命名一条指令：先用旧映射查出源操作数，再为目的寄存器分配新的物理寄存器。
static void rename_inst(const Uop *u) {
  IQEntry e = { .u = *u, .ps1 = rat[u->rs1], .ps2 = rat[u->rs2] };
  if (u->rd) {
    e.pd = freelist[fl_head]; fl_head = (fl_head + 1) % NPHYS; fl_n--;
    ready[e.pd] = 0;
    rat[u->rd] = e.pd;
  }
  e.r1 = ready[e.ps1]; e.r2 = ready[e.ps2];
  iq[niq++] = e;
}

// 唤醒：一个物理寄存器的值就要算出时，把它的编号送给发射队列里所有的表项比较。
static void wakeup(int tag) {
  ready[tag] = 1;
  for (int i = 0; i < niq; i++) {
    if (iq[i].ps1 == tag) iq[i].r1 = 1;
    if (iq[i].ps2 == tag) iq[i].r2 = 1;
  }
}

void step(void) {
  cycle++;
  if (cycle == 1) init();

  // 写回
  for (int i = 0; i < nfl; ) {
    Flight *f = &fl[i];
    if (cycle <= f->t0 + f->u.lat) { i++; continue; }
    if (f->u.kind == SW) DMEM(f->addr) = f->b;
    if (f->u.rd) prf[f->pd] = f->res;
    mark(f->u.seq, 'W'); retired++;
    fl[i] = fl[--nfl];
  }

  // 执行：发射之后的第一个周期读物理寄存器堆，算出结果
  for (int i = 0; i < nfl; i++) {
    Flight *f = &fl[i]; const Uop *u = &f->u;
    mark(u->seq, 'X');
    if (cycle != f->t0 + 1) continue;
    uint32_t a = prf[f->ps1], b = prf[f->ps2];
    f->b = b;
    f->addr = a + u->imm;
    f->res = u->kind == LW ? DMEM(f->addr) : result(u, a, b);
  }

  // 选择：从发射队列里按程序顺序挑出就绪的指令，最多两条
  int nmem = 0, nmul = 0, issued = 0, older_mem = 0;
  for (int i = 0; i < niq && issued < WIDTH; ) {
    IQEntry *e = &iq[i]; const Uop *u = &e->u;
    int ok = e->r1 && e->r2                       // 两个源操作数都已就绪
          && !(is_mem(u) && (nmem || older_mem))  // 一个访存单元，访存指令保持程序顺序
          && !(u->kind == MUL && nmul);           // 一个乘法器
    if (!ok) { older_mem |= is_mem(u); i++; continue; }
    nmem += is_mem(u); nmul += u->kind == MUL;
    wq[nwq++] = (Wake){ e->pd, cycle + u->lat - 1 };  // 结果就绪前一个周期广播
    fl[nfl++] = (Flight){ .u = e->u, .ps1 = e->ps1, .ps2 = e->ps2, .pd = e->pd,
                          .t0 = cycle };
    mark(u->seq, 'I');
    memmove(iq + i, iq + i + 1, (--niq - i) * sizeof iq[0]);
    issued++;
  }

  // 重命名：从取指队列移进发射队列
  for (int n = 0; n < WIDTH && fqn > 0 && niq < IQSIZE; n++) {
    if (fq[0].rd && fl_n == 0) break;  // 没有空闲的物理寄存器
    rename_inst(&fq[0]);
    mark(fq[0].seq, 'R');
    memmove(fq, fq + 1, --fqn * sizeof fq[0]);
  }

  // 广播：到点的唤醒信号送给发射队列，下个周期被唤醒的指令就可以参加选择
  for (int i = 0; i < nwq; ) {
    if (wq[i].at != cycle) { i++; continue; }
    if (wq[i].tag) wakeup(wq[i].tag);
    wq[i] = wq[--nwq];
  }

  fetch();
}

int halted(void) { return niq == 0 && nfl == 0 && fqn == 0 && pc >= prog_end; }
uint32_t reg(int r) { return prf[rat[r]]; }
