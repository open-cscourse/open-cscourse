// 分支预测器的接口。流水线只通过这两个函数使用预测器，换一个预测器不需要改流水线。
#include <stdint.h>

typedef struct {
  const char *name;
  // 询问分支指令（地址为 pc，跳转目标为 target）是否会跳转：返回 1 表示预测跳转。
  int (*predict)(uint32_t pc, uint32_t target);
  // 分支的真实结果 taken 确定之后，用它训练预测器。
  void (*update)(uint32_t pc, int taken);
} Predictor;

extern const Predictor *bp;            // 当前使用的预测器，默认是总不跳转
int bp_select(const char *name);       // 按名字选择预测器，名字不存在时返回 0
