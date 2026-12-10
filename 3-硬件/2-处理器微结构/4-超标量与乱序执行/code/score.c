// 记分板：窗口里的指令可以不按程序顺序发射，记分板负责检查 RAW、WAW 和 WAR 三种相关。
#include "core.h"

enum { WINDOW = 16 };
// 一条正在执行单元里的指令
typedef struct { Uop u; int t0; uint32_t b, addr, res; } Flight;

static Uop win[WINDOW];  // 译码之后等待发射的指令，按程序顺序排列
static int nwin;
static Flight fl[32];  // 正在执行的指令
static int nfl;
static int ready_at[32];  // 每个寄存器的值最早在哪个周期可以被发射的指令使用

// 错误路径上的指令全部作废，并让取指从 newpc 重新开始。
static void squash_after(long seq, uint32_t newpc) {
  for (int i = 0; i < fqn; i++) mark(fq[i].seq, '#');
  fqn = 0; pc = newpc; no_fetch = 1;
  for (int i = 0; i < nwin; ) {
    if (win[i].seq > seq) { mark(win[i].seq, '#'); win[i] = win[--nwin]; } else i++;
  }
  for (int i = 0; i < nfl; ) {
    if (fl[i].u.seq > seq) {
      mark(fl[i].u.seq, '#'); ready_at[fl[i].u.rd] = 0; fl[i] = fl[--nfl];
    } else i++;
  }
}

void step(void) {
  cycle++;

  // 写回：最后一个执行周期的下一个周期，结果写进寄存器堆，sw 写进存储器
  for (int i = 0; i < nfl; ) {
    Flight *f = &fl[i];
    if (cycle <= f->t0 + f->u.lat) { i++; continue; }
    if (f->u.kind == SW) DMEM(f->addr) = f->b;
    if (f->u.rd) x[f->u.rd] = f->res;
    mark(f->u.seq, 'W'); retired++;
    fl[i] = fl[--nfl];
  }

  // 执行：发射之后的第一个周期读操作数并算出结果，beq 在这里发现预测是否正确
  long bad = -1; uint32_t newpc = 0;
  for (int i = 0; i < nfl; i++) {
    Flight *f = &fl[i]; const Uop *u = &f->u;
    mark(u->seq, 'X');
    if (cycle != f->t0 + 1) continue;
    uint32_t a = x[u->rs1], b = x[u->rs2];
    f->b = b;
    f->addr = a + u->imm;
    f->res = u->kind == LW ? DMEM(f->addr) : result(u, a, b);
    if (u->kind == BEQ && (a == b) != u->pred && (bad < 0 || u->seq < bad)) {
      bad = u->seq; newpc = a == b ? u->pc + u->imm : u->pc + 4;
    }
  }
  if (bad >= 0) squash_after(bad, newpc);

  // 发射：扫描整个窗口，按程序顺序挑选可以发射的指令，最多两条
  int nmem = 0, nmul = 0, issued = 0;
  for (int i = 0; i < nwin && issued < WIDTH; ) {
    Uop *u = &win[i];
    // 源操作数是否已经算出（RAW），上一个写同一寄存器的指令是否已经写回（WAW）
    int ok = ready_at[u->rs1] <= cycle && ready_at[u->rs2] <= cycle &&
             ready_at[u->rd] <= cycle;
    for (int j = 0; j < i && ok; j++) {       // 再和窗口里更老、还没有发射的指令比较
      const Uop *o = &win[j];
      ok = !(o->rd && (o->rd == u->rs1 || o->rd == u->rs2))   // RAW
        && !(o->rd && o->rd == u->rd)                           // WAW
        && !(u->rd && (u->rd == o->rs1 || u->rd == o->rs2))    // WAR
        && o->kind != BEQ                                       // 不越过未发射的分支
        && !(is_mem(o) && is_mem(u));                           // 访存指令保持程序顺序
    }
    if (ok && is_mem(u) && nmem) ok = 0;       // 只有一个访存单元
    if (ok && u->kind == MUL && nmul) ok = 0;  // 只有一个乘法器
    if (!ok) { i++; continue; }
    nmem += is_mem(u); nmul += u->kind == MUL;
    if (u->rd) ready_at[u->rd] = cycle + u->lat;
    fl[nfl++] = (Flight){ .u = *u, .t0 = cycle };
    mark(u->seq, 'I');
    memmove(win + i, win + i + 1, (--nwin - i) * sizeof win[0]);
    issued++;
  }

  // 译码：从取指队列移进窗口
  for (int n = 0; n < WIDTH && fqn > 0 && nwin < WINDOW; n++) {
    win[nwin++] = fq[0];
    mark(fq[0].seq, 'R');
    memmove(fq, fq + 1, --fqn * sizeof fq[0]);
  }

  fetch();
}

int halted(void) { return nwin == 0 && nfl == 0 && fqn == 0 && pc >= prog_end; }
uint32_t reg(int r) { return x[r]; }
