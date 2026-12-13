/* 各步共用的两个小东西：把原因编号译成话，以及看一条指令占几个字节。 */
#include "trap.h"

const char *cause_name(u64 cause) {
  if (cause & CAUSE_INTR) return cause == (CAUSE_INTR | CAUSE_TIMER_M) ? "计时器中断" : "中断";
  switch (cause) {
    case CAUSE_ILLEGAL: return "非法指令";
    case CAUSE_BREAKPOINT: return "断点";
    case CAUSE_LOAD_FAULT: return "取数访问故障";
    case CAUSE_STORE_FAULT: return "存数访问故障";
    case CAUSE_ECALL_U: return "来自用户态的环境调用";
    case CAUSE_ECALL_M: return "来自机器态的环境调用";
    default: return "别的原因";
  }
}

/* 一条指令占几个字节：压缩指令的最低两位不是 11，它只有两个字节。 */
int inst_len(u64 pc) { return (*(volatile u32 *)pc & 3) == 3 ? 4 : 2; }
