// 第 4 步：访存合并。一条访存指令带着 32 个地址进入合并器，合并器按 32 字节的事务粒度
// 数出这些地址落在几个事务里，访存端口每拍只送得出一个事务。参数是取数的下标怎么算：
// seq 连续，stride 跨步，rand 随机。回写的下标三种写法都是连续的。
#include "simt.h"

enum { PC_LD = 0, PC_ST = 1 + THEN_MAD, NINS = PC_ST + 1 };
enum { SLOTS = 64, NSLOT = 16, GROUP = 4 };

typedef struct { long base; int pc; long dep; uint32_t x[WARP], v[WARP]; } Slot;

static Slot sl[SLOTS];
static const char *mode = "seq";
static long stride = 1, next_warp, port_free, ld_trans, req_bytes;

static long index_of(long i) {
  if (!strcmp(mode, "stride")) return (i * stride) & (N - 1);
  if (!strcmp(mode, "rand")) { uint32_t h = src(i); return (h ^ (h >> 9)) & (N - 1); }
  return i;
}

// 合并器：把 32 个字节地址归到 32 字节的事务里，数出互不相同的事务有几个。
static int coalesce(const long *addr) {
  long sec[WARP];
  int n = 0;
  for (int l = 0; l < WARP; l++) {
    long s = addr[l] / SECTOR;
    int seen = 0;
    for (int k = 0; k < n; k++) if (sec[k] == s) { seen = 1; break; }
    if (!seen) sec[n++] = s;
  }
  return n;
}

// 一条访存指令：占一个发射槽，再按事务数占住访存端口，数据在端口送完之后还要等一个延迟。
static long memory(long cycle, const long *addr, int is_load) {
  int t = coalesce(addr);
  long start = cycle > port_free ? cycle : port_free;
  port_free = start + t;
  st.trans += t;
  req_bytes += (long)WARP * ELEM;
  if (is_load) ld_trans += t;
  return start + t + LAT_MEM;
}

uint32_t refval(long i) { return poly(src(index_of(i)), THEN_MAD); }

static int fill(int s, long cycle) {
  if (next_warp >= NWARP) return 0;
  sl[s].base = next_warp++ * WARP;
  sl[s].pc = PC_LD;
  sl[s].dep = cycle;
  for (int l = 0; l < WARP; l++) {
    sl[s].x[l] = src(index_of(sl[s].base + l));
    sl[s].v[l] = (uint32_t)(2 * THEN_MAD + 1);
  }
  return 1;
}

void run(int argc, char **argv) {
  if (argc > 1) mode = argv[1];
  if (argc > 2) stride = atol(argv[2]);
  for (int s = 0; s < NSLOT; s++) sl[s].base = -1;
  for (int s = 0; s < NSLOT; s++) fill(s, 0);
  long cycle = 0, left = NWARP, addr[WARP];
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
    if (pick < 0) { st.idle++; cycle++; continue; }
    Slot *p = &sl[pick];
    rr = (pick % GROUP) + 1;
    st.insts++;
    st.lane_ops += WARP;
    if (p->pc == PC_LD) {
      for (int l = 0; l < WARP; l++) addr[l] = index_of(p->base + l) * ELEM;
      p->dep = memory(cycle, addr, 1);
    } else if (p->pc < PC_ST) {
      int k = THEN_MAD - p->pc;
      for (int l = 0; l < WARP; l++) p->v[l] = p->v[l] * p->x[l] + (uint32_t)(2 * k + 1);
      p->dep = cycle + LAT_ALU;
    } else {
      for (int l = 0; l < WARP; l++) addr[l] = (p->base + l) * ELEM;
      memory(cycle, addr, 0);
      for (int l = 0; l < WARP; l++) y[p->base + l] = p->v[l];
    }
    if (++p->pc > PC_ST) { left--; p->base = -1; fill(pick, cycle + 1); }
    cycle++;
  }
  st.cycles = cycle;
  snprintf(note, sizeof note, "mode=%s stride=%ld ld_trans=%ld ld_eff=%.3f eff=%.3f",
           mode, stride, ld_trans, (double)NWARP * WARP * ELEM / (double)(ld_trans * SECTOR),
           (double)req_bytes / (double)(st.trans * SECTOR));
}
