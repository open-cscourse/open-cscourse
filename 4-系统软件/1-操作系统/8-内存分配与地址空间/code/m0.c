// 第 0 步：把内存当成一整块连续空间的分配器模拟。任务必须整段连续地装入，
// 装入策略由命令行给出（f 首次适配、b 最佳适配、w 最坏适配），每个刻度释放到期的任务。
// 用法：./m0 f|b|w [紧凑化阈值]，第二个参数非零时一旦出现外部碎片就整体紧凑化一次。
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { MEM = 1 << 20, TICKS = 2000, WIN = 250, MAXJOB = 4096, MAXHOLE = 4096 };

static unsigned long long seed = 20260408;
static unsigned rnd(unsigned n) {                  // 固定种子的线性同余发生器，结果与机器无关
  seed = seed * 6364136223846793005ULL + 1442695040888963407ULL;
  return (unsigned)((seed >> 33) % n);
}

typedef struct { long start, size; int end; int live; } Job;
typedef struct { long start, size; } Hole;

static Job job[MAXJOB];
static int njob;
static Hole hole[MAXHOLE];
static int nhole;

// 按地址顺序维护空闲区间表。释放一段之后与左右相邻的空闲区间合并，
// 这样“相邻的空闲区间各自为政”这种假碎片就不会混进统计里。
static void release(long start, long size) {
  int i = 0;
  while (i < nhole && hole[i].start < start) i++;
  memmove(&hole[i + 1], &hole[i], (size_t)(nhole - i) * sizeof(Hole));
  hole[i] = (Hole){ start, size };
  nhole++;
  if (i + 1 < nhole && hole[i].start + hole[i].size == hole[i + 1].start) {
    hole[i].size += hole[i + 1].size;
    memmove(&hole[i + 1], &hole[i + 2], (size_t)(nhole - i - 2) * sizeof(Hole));
    nhole--;
  }
  if (i > 0 && hole[i - 1].start + hole[i - 1].size == hole[i].start) {
    hole[i - 1].size += hole[i].size;
    memmove(&hole[i], &hole[i + 1], (size_t)(nhole - i - 1) * sizeof(Hole));
    nhole--;
  }
}

// 三种装入策略只差一行比较：首次适配取第一个放得下的空洞，最佳适配取放得下的里面最小的，
// 最坏适配取最大的。返回被选中的空洞下标，没有放得下的空洞时返回 -1。
static int choose(long size, char policy) {
  int pick = -1;
  for (int i = 0; i < nhole; i++) {
    if (hole[i].size < size) continue;       // 放不下，跳过
    if (policy == 'f') return i;             // 首次适配，第一个放得下的就用
    if (pick < 0) pick = i;
    else if (policy == 'b' ? hole[i].size < hole[pick].size
                           : hole[i].size > hole[pick].size)
      pick = i;                              // 最佳适配取最小的，最坏适配取最大的
  }
  return pick;
}

static long take(int i, long size) {               // 从第 i 个空洞的低端切走 size 个字节
  long at = hole[i].start;
  hole[i].start += size;
  hole[i].size -= size;
  if (hole[i].size == 0) {
    memmove(&hole[i], &hole[i + 1], (size_t)(nhole - i - 1) * sizeof(Hole));
    nhole--;
  }
  return at;
}

// 紧凑化：把所有在用的任务按地址顺序挪到内存低端，空闲空间并成尾部的一整块。
// 返回这次搬运的字节数，它正是“必须连续”这个约束要付的搬家费。
static long compact(void) {
  long moved = 0, next = 0;
  for (int k = 0; k < njob; k++) {
    if (!job[k].live) continue;
    if (job[k].start != next) moved += job[k].size;
    job[k].start = next;
    next += job[k].size;
  }
  nhole = 0;
  if (next < MEM) hole[nhole++] = (Hole){ next, MEM - next };
  return moved;
}

int main(int argc, char **argv) {
  char policy = argc > 1 ? argv[1][0] : 'f';
  int do_compact = argc > 2 ? atoi(argv[2]) : 0;
  long pending = 0;
  int pend_dur = 0;
  long placed = 0, blocked = 0, extfrag = 0, moved = 0, compactions = 0;
  long sum_holes = 0, sum_live = 0, sum_used = 0, sum_free = 0, sum_max = 0;
  long win_holes = 0, win_used = 0, win_extfrag = 0, last_extfrag = 0;

  hole[nhole++] = (Hole){ 0, MEM };
  for (int t = 0; t < TICKS; t++) {
    for (int k = 0; k < njob; k++)                 // 先释放这一刻到期的任务
      if (job[k].live && job[k].end == t) { job[k].live = 0; release(job[k].start, job[k].size); }

    for (;;) {                                     // 再按先来先服务装入，装不下就停在队头
      if (pending == 0) {
        pending = 8192 + 1024 * (long)rnd(185);    // 任务大小 8 KiB 到 192 KiB
        pend_dur = 1 + (int)rnd(40);               // 驻留 1 到 40 个刻度
      }
      int i = choose(pending, policy);
      if (i < 0) {
        long free_total = 0;
        for (int h = 0; h < nhole; h++) free_total += hole[h].size;
        blocked++;
        if (free_total >= pending) {               // 总量够而没有一块够，这才是外部碎片
          extfrag++;
          if (do_compact) { moved += compact(); compactions++; continue; }
        }
        break;
      }
      if (njob == MAXJOB) break;
      job[njob++] = (Job){ take(i, pending), pending, t + pend_dur, 1 };
      placed++;
      pending = 0;
    }

    long used = 0, free_total = 0, max_hole = 0;
    int live = 0;
    for (int k = 0; k < njob; k++) if (job[k].live) { used += job[k].size; live++; }
    for (int h = 0; h < nhole; h++) {
      free_total += hole[h].size;
      if (hole[h].size > max_hole) max_hole = hole[h].size;
    }
    sum_holes += nhole, sum_live += live, sum_used += used;
    sum_free += free_total, sum_max += max_hole;
    win_holes += nhole, win_used += used, win_extfrag = extfrag;
    if ((t + 1) % WIN == 0) {                      // 每个窗口报一次，看碎片怎样涨到平衡
      printf("t=%d holes=%.2f used=%.3f extfrag=%.3f\n", t + 1, (double)win_holes / WIN,
             (double)win_used / ((double)MEM * WIN), (double)(win_extfrag - last_extfrag) / WIN);
      win_holes = win_used = 0;
      last_extfrag = win_extfrag;
    }
  }

  long tail = moved;
  if (!do_compact) tail = compact();
  printf("policy=%c placed=%ld blocked=%ld extfrag=%ld holes=%.2f live=%.2f"
         " ratio=%.2f util=%.3f maxfree=%.3f move=%ld compactions=%ld\n",
         policy, placed, blocked, extfrag,
         (double)sum_holes / TICKS, (double)sum_live / TICKS,
         (double)sum_holes / (double)sum_live, (double)sum_used / ((double)MEM * TICKS),
         (double)sum_max / (double)sum_free, tail, compactions);
  return 0;
}
