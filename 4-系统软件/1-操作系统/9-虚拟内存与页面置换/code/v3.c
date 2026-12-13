// 第 3 步：页面置换模拟器。在同一串页号上比较最优、先进先出、最近最少使用、时钟和
// 第二次机会五种策略的缺页次数，并造出先进先出的贝拉迪异常。
// 用法：v3 locality | cycle <页数> | belady | list <页号…>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { MAXREF = 400000, MAXFRAME = 256, MAXPAGE = 4096 };

static int ref[MAXREF];                             // 引用串：第 i 次访问落在哪个页
static int nxt[MAXREF];                             // 这一次访问的页下一次出现在第几位
static int nref;

static unsigned long seed;
static unsigned long rnd(void) {                    // 固定的种子，每次跑出同一条串
  seed ^= seed << 13; seed ^= seed >> 7; seed ^= seed << 17;
  return seed;
}

// 带局部性的引用串：每个阶段在一个 win 个页的窗口里访问 per 次，其中十分之一跳出窗口；
// 阶段之间窗口整体挪位置，于是得到一串此起彼伏的工作集。
static void gen_locality(int pages, int win, int phases, int per) {
  nref = 0;
  for (int ph = 0; ph < phases; ph++) {
    int base = (int)(rnd() % (unsigned long)(pages - win));
    for (int i = 0; i < per && nref < MAXREF; i++)
      ref[nref++] = (rnd() % 10 == 0) ? (int)(rnd() % (unsigned long)pages)
                                      : base + (int)(rnd() % (unsigned long)win);
  }
}

static void gen_cycle(int pages, int rounds) {      // 循环扫一个窗口：最近最少使用的死穴
  nref = 0;
  for (int r = 0; r < rounds; r++)
    for (int p = 0; p < pages && nref < MAXREF; p++) ref[nref++] = p;
}

static void gen_list(int n, char **argv) {          // 直接给出一串页号
  nref = 0;
  for (int i = 0; i < n && nref < MAXREF; i++) ref[nref++] = atoi(argv[i]);
}

static void prepare(void) {                         // 为最优策略算出每次访问的下一次出现
  static int last[MAXPAGE];
  for (int p = 0; p < MAXPAGE; p++) last[p] = nref;
  for (int i = nref - 1; i >= 0; i--) { nxt[i] = last[ref[i]]; last[ref[i]] = i; }
}

// 在 nf 个页框上跑一种策略。pol 取 'o' 最优、'f' 先进先出、'l' 最近最少使用、
// 'c' 时钟、's' 第二次机会。sweeps 返回指针扫过的格数，即找一个牺牲页要走多远。
static long run(char pol, int nf, long *sweeps) {
  int page[MAXFRAME], refbit[MAXFRAME], use[MAXFRAME];
  long stamp[MAXFRAME];
  int queue[MAXFRAME], qn = 0, hand = 0;
  long faults = 0, clk = 0, walked = 0;
  for (int i = 0; i < nf; i++) { page[i] = -1; refbit[i] = 0; stamp[i] = 0; use[i] = 0; }
  for (int i = 0; i < nref; i++) {
    int p = ref[i], at = -1;
    for (int j = 0; j < nf; j++) if (page[j] == p) { at = j; break; }
    clk++;
    if (at >= 0) {                                  // 命中：记下时间戳、置访问位、更新下次使用
      stamp[at] = clk;
      refbit[at] = 1;
      use[at] = nxt[i];
      continue;
    }
    faults++;
    int victim = -1;
    for (int j = 0; j < nf; j++) if (page[j] == -1) { victim = j; break; }
    if (victim < 0) {
      if (pol == 'l') {                             // 逐出时间戳最小的，即最久没被用过的
        victim = 0;
        for (int j = 1; j < nf; j++) if (stamp[j] < stamp[victim]) victim = j;
      } else if (pol == 'o') {                      // 逐出下一次使用最晚的
        victim = 0;
        for (int j = 1; j < nf; j++) if (use[j] > use[victim]) victim = j;
      } else if (pol == 'f') {                      // 逐出进来得最早的
        victim = queue[0];
        for (int j = 1; j < qn; j++) queue[j - 1] = queue[j];
        qn--;
      } else if (pol == 'c') {                      // 时钟：指针上的访问位是 1 就清零放过
        for (;;) {
          walked++;
          int h = hand;
          hand = (hand + 1) % nf;
          if (!refbit[h]) { victim = h; break; }
          refbit[h] = 0;
        }
      } else {                                      // 第二次机会：队头访问位是 1 就挂回队尾
        for (;;) {
          walked++;
          int h = queue[0];
          for (int j = 1; j < qn; j++) queue[j - 1] = queue[j];
          qn--;
          if (!refbit[h]) { victim = h; break; }
          refbit[h] = 0;
          queue[qn++] = h;
        }
      }
    }
    page[victim] = p;
    stamp[victim] = clk;
    refbit[victim] = 0;
    use[victim] = nxt[i];
    if (pol == 'f' || pol == 's') queue[qn++] = victim;
  }
  if (sweeps) *sweeps = walked;
  return faults;
}

int main(int argc, char **argv) {
  const char *what = argc > 1 ? argv[1] : "locality";
  int frames[16], nfr = 0;
  seed = 88172645463325252UL;
  if (strcmp(what, "locality") == 0) {
    gen_locality(256, 16, 200, 1000);
    int f[] = { 8, 16, 20, 24, 32, 48, 64, 128 };
    for (unsigned i = 0; i < sizeof f / sizeof *f; i++) frames[nfr++] = f[i];
  } else if (strcmp(what, "cycle") == 0) {
    int w = argc > 2 ? atoi(argv[2]) : 8;
    gen_cycle(w, 2000);
    int f[] = { w / 2, w - 2, w - 1, w };
    for (unsigned i = 0; i < sizeof f / sizeof *f; i++) frames[nfr++] = f[i];
  } else if (strcmp(what, "belady") == 0) {
    char *s[] = { "1", "2", "3", "4", "1", "2", "5", "1", "2", "3", "4", "5" };
    gen_list(12, s);
    int f[] = { 3, 4, 5 };
    for (unsigned i = 0; i < sizeof f / sizeof *f; i++) frames[nfr++] = f[i];
  } else {
    gen_list(argc - 2, argv + 2);
    int f[] = { 3, 4 };
    for (unsigned i = 0; i < sizeof f / sizeof *f; i++) frames[nfr++] = f[i];
  }
  prepare();
  printf("trace=%s refs=%d\n", what, nref);
  printf("frames OPT FIFO LRU CLOCK SECOND clock_steps\n");
  for (int i = 0; i < nfr; i++) {
    long sw = 0;
    long o = run('o', frames[i], NULL), ff = run('f', frames[i], NULL);
    long l = run('l', frames[i], NULL), c = run('c', frames[i], &sw);
    long s = run('s', frames[i], NULL);
    printf("f=%d %ld %ld %ld %ld %ld %.2f\n", frames[i], o, ff, l, c, s, (double)sw / c);
  }
  return 0;
}
