// 第 2 步：用线程束切换掩盖延迟。SM 里有 W 个线程束槽位和一条发射槽，每拍从驻留的线程束里
// 挑一个操作数已就绪的发射出去。取数要等 LAT_MEM 拍，相邻两条乘加之间要等 LAT_ALU 拍。
// 第二个参数是两级调度的分组大小，不给或给 0 就是在全部槽位上轮询。
#include "simt.h"

enum { PC_LD = 0, PC_MAD = 1, PC_ST = 1 + THEN_MAD };   // 一个线程束的 17 条指令
enum { SLOTS = 64 };

typedef struct {
  long base;       // 这个线程束负责的第一个元素，为 -1 表示槽位空着
  int pc;          // 下一条要发射的指令
  long dep;        // 这条指令的操作数最早在哪一拍就绪
  uint32_t x[WARP], v[WARP];
} Slot;

static Slot sl[SLOTS];
static int nslot = 16, group;
static long next_warp;

// 把队列里的下一个线程束放进空槽位。资源一直占着，直到它把最后一条指令发射出去。
static int fill(int s, long cycle) {
  if (next_warp >= NWARP) return 0;
  sl[s].base = next_warp++ * WARP;
  sl[s].pc = PC_LD;
  sl[s].dep = cycle;
  for (int l = 0; l < WARP; l++) {
    sl[s].x[l] = src(sl[s].base + l);
    sl[s].v[l] = (uint32_t)(2 * THEN_MAD + 1);
  }
  return 1;
}

// 发射一条指令，并算出它在 32 条通道上的结果；返回这个线程束是否已经做完。
static int fire(int s, long cycle) {
  Slot *p = &sl[s];
  st.insts++;
  st.lane_ops += WARP;
  if (p->pc == PC_LD) {
    p->dep = cycle + LAT_MEM;                  // 取数的结果要等几百拍才回来
  } else if (p->pc < PC_ST) {
    int k = THEN_MAD - p->pc;                  // 第 pc 条乘加用的是第 k 个系数
    for (int l = 0; l < WARP; l++) p->v[l] = p->v[l] * p->x[l] + (uint32_t)(2 * k + 1);
    p->dep = cycle + LAT_ALU;                  // 后一条乘加要等前一条的结果
  } else {
    for (int l = 0; l < WARP; l++) y[p->base + l] = p->v[l];
  }
  return ++p->pc > PC_ST;
}

uint32_t refval(long i) { return poly(src(i), THEN_MAD); }

void run(int argc, char **argv) {
  if (argc > 1) nslot = atoi(argv[1]);
  if (argc > 2) group = atoi(argv[2]);
  int g = group > 0 ? group : nslot, ng = (nslot + g - 1) / g, cg = 0, rr = 0;
  for (int s = 0; s < nslot; s++) sl[s].base = -1;
  for (int s = 0; s < nslot; s++) fill(s, 0);
  long cycle = 0, left = NWARP;
  while (left > 0) {
    int pick = -1;
    for (int t = 0; t < ng && pick < 0; t++) {       // 先在当前分组里找，找不到再换一组
      int gi = (cg + t) % ng;
      for (int k = 0; k < g; k++) {
        int s = gi * g + (rr + k) % g;
        if (s < nslot && sl[s].base >= 0 && sl[s].dep <= cycle) { pick = s; cg = gi; break; }
      }
    }
    if (pick < 0) {
      st.idle++;
    } else {
      rr = (pick % g) + 1;
      if (fire(pick, cycle)) {                       // 做完了就把下一个线程束放进来
        left--;
        sl[pick].base = -1;
        fill(pick, cycle + 1);
      }
    }
    cycle++;
  }
  st.cycles = cycle;
  snprintf(note, sizeof note, "slots=%d group=%d", nslot, g);
}
