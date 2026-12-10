#include "bp.h"
#include <string.h>

#define N 256                                   // 各个表的项数
#define IDX(pc) ((pc) / 4 % N)                  // 用指令地址的低位做下标，指令按 4 字节对齐
#define UNUSED __attribute__((unused))          // 有的预测器用不到某个参数

// 静态预测：不看历史，只看分支本身。
static int never_predict(UNUSED uint32_t pc, UNUSED uint32_t target) { return 0; }
static int btfn_predict(uint32_t pc, uint32_t target) { return target < pc; }   // 向后跳转
static void no_update(UNUSED uint32_t pc, UNUSED int taken) {}

// 1 位预测器：每个下标一位，记住这条分支上一次是否跳转。
static uint8_t last[N];
static int one_predict(uint32_t pc, UNUSED uint32_t target) { return last[IDX(pc)]; }
static void one_update(uint32_t pc, int taken) { last[IDX(pc)] = taken; }

// 2 位饱和计数器：0、1 预测不跳转，2、3 预测跳转；跳转加一，不跳转减一，到 0 和 3 为止。
static uint8_t ctr[N];                          // 初值为 0，相当于强不跳转
static int two_predict(uint32_t pc, UNUSED uint32_t target) { return ctr[IDX(pc)] >= 2; }
static void bump(uint8_t *c, int taken) {
  if (taken) { if (*c < 3) (*c)++; }
  else if (*c > 0) (*c)--;
}
static void two_update(uint32_t pc, int taken) { bump(&ctr[IDX(pc)], taken); }

// gshare：把最近 HBITS 次分支的结果（全局历史）与 pc 异或，得到计数器的下标。
#define HBITS 5
static uint8_t gctr[N];
static uint32_t ghist;                          // 最低位是最近一次分支的结果，1 表示跳转
static uint32_t gidx(uint32_t pc) { return (IDX(pc) ^ ghist) % N; }
static int gshare_predict(uint32_t pc, UNUSED uint32_t target) { return gctr[gidx(pc)] >= 2; }
static void gshare_update(uint32_t pc, int taken) {
  bump(&gctr[gidx(pc)], taken);
  ghist = ((ghist << 1) | (uint32_t)taken) & ((1u << HBITS) - 1);   // 先用旧历史定位计数器，再移入新结果
}

// 锦标赛预测器：2 位计数器与 gshare 各自预测，再由选择器表按 pc 决定听谁的。
static uint8_t choose[N];                       // 2、3 表示这条分支上 gshare 更可靠
static int tour_predict(uint32_t pc, uint32_t target) {
  return choose[IDX(pc)] >= 2 ? gshare_predict(pc, target) : two_predict(pc, target);
}
static void tour_update(uint32_t pc, int taken) {
  int a = two_predict(pc, 0), b = gshare_predict(pc, 0);
  if (a != b) bump(&choose[IDX(pc)], b == taken);   // 只有两者不一致时，选择器才学到东西
  two_update(pc, taken);
  gshare_update(pc, taken);
}

static const Predictor all[] = {
  { "never",      never_predict,  no_update },
  { "btfn",       btfn_predict,   no_update },
  { "one_bit",    one_predict,    one_update },
  { "two_bit",    two_predict,    two_update },
  { "gshare",     gshare_predict, gshare_update },
  { "tournament", tour_predict,   tour_update },
};

const Predictor *bp = &all[0];

int bp_select(const char *name) {
  for (unsigned i = 0; i < sizeof all / sizeof all[0]; i++)
    if (!strcmp(all[i].name, name)) { bp = &all[i]; return 1; }
  return 0;
}
