/* 平台实现之二：前面有 OpenSBI，内核跑在监管模式，串口与复位设备都归固件管，
   三样例程改为通过 ecall 请求固件代劳。接口与 uart.c 完全一样。 */
#include "platform.h"

#define EXT_LEGACY_PUTCHAR 0x01UL     /* 旧扩展，SBI 2.0 已声明弃用 */
#define EXT_DBCN 0x4442434EUL         /* "DBCN"，SBI 2.0 的调试控制台扩展 */
#define EXT_SRST 0x53525354UL         /* "SRST"，系统复位扩展 */
#define EXT_BASE 0x10UL

extern char _end[];
struct heap heap = { 0, 0 };

/* SBI 的调用约定：a7 放扩展号，a6 放功能号，a0 起放参数，
   返回时 a0 是错误码、a1 是返回值，其余寄存器由被调用方保证不变。 */
struct sbiret { long error, value; };

static struct sbiret ecall(u64 eid, u64 fid, u64 a0_, u64 a1_, u64 a2_) {
  register u64 a0 __asm__("a0") = a0_;
  register u64 a1 __asm__("a1") = a1_;
  register u64 a2 __asm__("a2") = a2_;
  register u64 a6 __asm__("a6") = fid;
  register u64 a7 __asm__("a7") = eid;
  __asm__ volatile ("ecall"
                    : "+r"(a0), "+r"(a1)
                    : "r"(a2), "r"(a6), "r"(a7)
                    : "memory");
  return (struct sbiret){ (long)a0, (long)a1 };
}

void putch(char ch) {
  ecall(EXT_DBCN, 2, (unsigned char)ch, 0, 0);   /* console_write_byte */
}

void halt(int code) {
  /* 复位类型 0 是关机，复位原因 0 是没有原因、1 是系统故障。 */
  ecall(EXT_SRST, 0, 0, code ? 1 : 0, 0);
  for (;;);
}

void heap_init(u64 mem_end) {
  heap.start = (void *)(((u64)_end + 15) & ~15UL);
  heap.end = (void *)mem_end;
}

long sbi_spec_version(void) { return ecall(EXT_BASE, 0, 0, 0, 0).value; }
long sbi_probe(u64 eid) { return ecall(EXT_BASE, 3, eid, 0, 0).value; }
