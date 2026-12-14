// 第 5 步：片上便笺与存储体冲突。一个线程块的 32 个线程束先各把一行数据写进便笺，
// 过一道屏障，再各读走一列，于是读的那一次 32 个地址全落在同一个存储体里。便笺分成
// 32 个存储体，一次访问要花的拍数等于落在同一个存储体里的互不相同的地址个数。
// 参数是每行末尾多留几个元素：0 不留，1 和 2 各留一个和两个。
#include "simt.h"

enum { PC_LD, PC_WR, PC_BAR, PC_RD, PC_MAD, PC_ST = PC_MAD + THEN_MAD, NINS };
enum { NSLOT = TILE, GROUP = 4, NBLOCK = N / (TILE * TILE) };

typedef struct { int pc, arrived; long dep; uint32_t x[WARP], v[WARP]; } Slot;

static Slot sl[NSLOT];
static long pad, spad_free, port_free, wr_cyc, rd_cyc;
static uint32_t spad[TILE * (TILE + 2)];

// 便笺的访问代价：数出最拥挤的那个存储体上有几个互不相同的地址，一拍只服务一个。
static int conflict(const long *word) {
  int worst = 1;
  for (int b = 0; b < BANKS; b++) {
    long seen[WARP];
    int n = 0;
    for (int l = 0; l < WARP; l++) {
      if (word[l] % BANKS != b) continue;
      int dup = 0;
      for (int k = 0; k < n; k++) if (seen[k] == word[l]) { dup = 1; break; }
      if (!dup) seen[n++] = word[l];
    }
    if (n > worst) worst = n;
  }
  return worst;
}

static long spad_access(long cycle, const long *word, long *acc) {
  int c = conflict(word);
  long start = cycle > spad_free ? cycle : spad_free;
  spad_free = start + c;
  st.bank_cyc += c;
  *acc += c;
  return start + c;
}

// 片外访存仍按第 4 步的事务模型计价，这里两次访存的 32 个地址都是连续的。
static long memory(long cycle) {
  long t = WARP * ELEM / SECTOR;
  long start = cycle > port_free ? cycle : port_free;
  port_free = start + t;
  st.trans += t;
  return start + t + LAT_MEM;
}

uint32_t refval(long i) {                       // 参考实现：块内转置之后再求多项式的值
  long blk = i / (TILE * TILE), r = (i / TILE) % TILE, c = i % TILE;
  return poly(src(blk * TILE * TILE + c * TILE + r), THEN_MAD);
}

void run(int argc, char **argv) {
  if (argc > 1) pad = atol(argv[1]);
  long row = TILE + pad, cycle = 0;
  for (long blk = 0; blk < NBLOCK; blk++) {
    long bbase = blk * TILE * TILE;
    for (int s = 0; s < NSLOT; s++) { sl[s] = (Slot){ 0, 0, cycle, { 0 }, { 0 } }; }
    int done = 0, cg = 0, rr = 0, ng = NSLOT / GROUP, arrived = 0;
    while (done < NSLOT) {
      int pick = -1;
      for (int t = 0; t < ng && pick < 0; t++) {
        int gi = (cg + t) % ng;
        for (int k = 0; k < GROUP; k++) {
          int s = gi * GROUP + (rr + k) % GROUP;
          if (sl[s].pc < NINS && sl[s].dep <= cycle &&
              !(sl[s].pc == PC_BAR && arrived < NSLOT)) { pick = s; cg = gi; break; }
        }
      }
      if (pick < 0) { st.idle++; cycle++; continue; }
      Slot *p = &sl[pick];
      long word[WARP];
      rr = (pick % GROUP) + 1;
      st.insts++;
      st.lane_ops += WARP;
      if (p->pc == PC_LD) {                      // 按行取数，32 个地址连在一起
        for (int l = 0; l < WARP; l++) p->x[l] = src(bbase + pick * TILE + l);
        p->dep = memory(cycle);
      } else if (p->pc == PC_WR) {               // 写便笺的第 pick 行
        for (int l = 0; l < WARP; l++) {
          word[l] = pick * row + l;
          spad[word[l]] = p->x[l];
        }
        p->dep = spad_access(cycle, word, &wr_cyc);
        arrived++;
      } else if (p->pc == PC_BAR) {              // 屏障：块里 32 个线程束都写完才往下走
        p->dep = cycle + 1;
      } else if (p->pc == PC_RD) {               // 读便笺的第 pick 列
        for (int l = 0; l < WARP; l++) {
          word[l] = l * row + pick;
          p->v[l] = (uint32_t)(2 * THEN_MAD + 1);
          p->x[l] = spad[word[l]];
        }
        p->dep = spad_access(cycle, word, &rd_cyc);
      } else if (p->pc < PC_ST) {
        int k = PC_ST - 1 - p->pc;
        for (int l = 0; l < WARP; l++) p->v[l] = p->v[l] * p->x[l] + (uint32_t)(2 * k + 1);
        p->dep = cycle + LAT_ALU;
      } else {
        for (int l = 0; l < WARP; l++) y[bbase + pick * TILE + l] = p->v[l];
        p->dep = memory(cycle);
      }
      if (++p->pc >= NINS) done++;
      cycle++;
    }
  }
  st.cycles = cycle;
  snprintf(note, sizeof note, "pad=%ld row=%ld wr=%ld rd=%ld rd_way=%ld",
           pad, row, wr_cyc, rd_cyc, rd_cyc / (NBLOCK * NSLOT));
}
