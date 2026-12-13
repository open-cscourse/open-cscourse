/* 第 4 步：这一次前面有固件。内核落在 0x80200000，固件把 hart 号放进 a0、
   把设备树的地址放进 a1，然后以监管模式跳进来。 */
#include "platform.h"

void heap_init(u64 mem_end);
long sbi_spec_version(void);
long sbi_probe(u64 eid);

extern char _image_start[];

int kmain(u64 hartid, u64 dtb) {
  u64 sstatus, satp;
  heap_init(0x88000000UL);
  __asm__ volatile ("csrr %0, sstatus" : "=r"(sstatus));
  __asm__ volatile ("csrr %0, satp" : "=r"(satp));
  print("入口     %p\n", (u64)_image_start);
  print("a0 hart  %lu\n", hartid);
  print("a1 dtb   %p  magic %x\n", dtb, *(volatile u32 *)dtb);
  print("sstatus  %p  satp %p\n", sstatus, satp);
  print("SBI 版本 %ld.%ld\n", sbi_spec_version() >> 24, sbi_spec_version() & 0xffffff);
  print("扩展 SRST %ld  DBCN %ld  HSM %ld\n",
        sbi_probe(0x53525354UL), sbi_probe(0x4442434EUL), sbi_probe(0x48534DUL));
  halt(0);
  return 0;
}
