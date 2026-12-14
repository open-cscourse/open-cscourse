// 第 3 步：分支发散。一个线程束只有一条指令流，一条分支把它劈成两半时，硬件给每条路径配一个
// 活跃掩码，两条路径先后执行，汇合之后恢复满掩码。参数是条件的写法：all 全取 then，
// warp 按线程束取，lane 按通道取；三种写法的有用工作量在 warp 与 lane 之间完全相同。
#include "simt.h"

enum { K_LD, K_BR, K_MAD, K_ST, MAXI = 2 + THEN_MAD + ELSE_MAD + TAIL_MAD + 1 };
enum { SLOTS = 64, NSLOT = 16, GROUP = 4 };     // 第 2 步测出这组参数刚好盖住延迟

typedef struct { int kind; uint32_t mask; int body; } Ins;
typedef struct {
  long base;
  int pc, ni;
  long dep;
  Ins ins[MAXI];
  uint32_t x[WARP], v[WARP];
} Slot;

static Slot sl[SLOTS];
static const char *mode = "lane";
static long next_warp, body_i, body_l, tail_i, tail_l;

// 条件为真的那些通道。all 全真；warp 让整个线程束取同一条路径；lane 让奇偶通道分开。
static uint32_t pmask(long base) {
  if (!strcmp(mode, "all")) return 0xFFFFFFFFu;
  if (!strcmp(mode, "warp")) return (base / WARP) % 2 ? 0u : 0xFFFFFFFFu;
  return 0xAAAAAAAAu;
}

static void emit(Slot *p, int kind, uint32_t mask, int body) {
  int act = __builtin_popcount(mask);
  p->ins[p->ni++] = (Ins){ kind, mask, body };
  st.insts++;
  st.lane_ops += act;
  if (body) { body_i++; body_l += act; } else if (kind == K_MAD) { tail_i++; tail_l += act; }
}

// 在掩码 mask 下走 m 条乘加，掩码外的通道不更新自己的 v，相当于屏蔽这些通道的输出。
static void emit_path(Slot *p, uint32_t mask, int m, int body) {
  for (int l = 0; l < WARP; l++)
    if (mask >> l & 1) p->v[l] = (uint32_t)(2 * m + 1);
  for (int k = m - 1; k >= 0; k--) {
    for (int l = 0; l < WARP; l++)
      if (mask >> l & 1) p->v[l] = p->v[l] * p->x[l] + (uint32_t)(2 * k + 1);
    emit(p, K_MAD, mask, body);
  }
}

static void build(Slot *p) {
  uint32_t full = 0xFFFFFFFFu, stack[4];
  int sp = 0;
  p->ni = 0;
  emit(p, K_LD, full, 0);
  emit(p, K_BR, full, 0);
  uint32_t t = full & pmask(p->base);
  stack[sp++] = full & ~t;                      // 压栈：另一条路径的掩码留着以后走
  if (t) emit_path(p, t, THEN_MAD, 1);          // 一条路径上一个活跃通道也没有就整条跳过
  uint32_t e = stack[--sp];                     // 弹栈：换另一条路径
  if (e) emit_path(p, e, ELSE_MAD, 1);
  for (int k = TAIL_MAD - 1; k >= 0; k--) {     // 汇合之后两条尾部乘加又是满掩码
    for (int l = 0; l < WARP; l++) p->v[l] = p->v[l] * p->x[l] + (uint32_t)(2 * k + 1);
    emit(p, K_MAD, full, 0);
  }
  emit(p, K_ST, full, 0);
}

static int fill(int s, long cycle) {
  if (next_warp >= NWARP) return 0;
  sl[s].base = next_warp++ * WARP;
  sl[s].pc = 0;
  sl[s].dep = cycle;
  for (int l = 0; l < WARP; l++) sl[s].x[l] = src(sl[s].base + l);
  build(&sl[s]);
  return 1;
}

uint32_t refval(long i) {                       // 参考实现：直接用 C 写的同一段逻辑
  uint32_t x = src(i), v;
  if (pmask(i / WARP * WARP) >> (i % WARP) & 1) v = poly(x, THEN_MAD);
  else v = poly(x, ELSE_MAD);
  for (int k = TAIL_MAD - 1; k >= 0; k--) v = v * x + (uint32_t)(2 * k + 1);
  return v;
}

void run(int argc, char **argv) {
  if (argc > 1) mode = argv[1];
  for (int s = 0; s < NSLOT; s++) sl[s].base = -1;
  for (int s = 0; s < NSLOT; s++) fill(s, 0);
  long cycle = 0, left = NWARP;
  int cg = 0, rr = 0, ng = NSLOT / GROUP;
  while (left > 0) {
    int pick = -1;
    for (int t = 0; t < ng && pick < 0; t++) {
      int gi = (cg + t) % ng;
      for (int k = 0; k < GROUP; k++) {
        int s = gi * GROUP + (rr + k) % GROUP;
        if (sl[s].base >= 0 && sl[s].dep <= cycle) { pick = s; cg = gi; break; }
      }
    }
    if (pick < 0) {
      st.idle++;
    } else {
      Slot *p = &sl[pick];
      rr = (pick % GROUP) + 1;
      int kind = p->ins[p->pc].kind;
      p->dep = cycle + (kind == K_LD ? LAT_MEM : LAT_ALU);
      if (++p->pc >= p->ni) {
        for (int l = 0; l < WARP; l++) y[p->base + l] = p->v[l];
        left--;
        p->base = -1;
        fill(pick, cycle + 1);
      }
    }
    cycle++;
  }
  st.cycles = cycle;
  snprintf(note, sizeof note, "mode=%s util=%.3f body=%ld body_util=%.3f tail_util=%.3f",
           mode, (double)st.lane_ops / (double)(st.insts * WARP), body_i,
           (double)body_l / (double)(body_i * WARP), (double)tail_l / (double)(tail_i * WARP));
}
