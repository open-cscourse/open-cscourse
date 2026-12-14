/* 用 /dev/kvm 写出的最小监控器：建一台虚拟机、给它一页内存和一个虚拟处理器，
 * 让它从 0x1000 开始执行七条指令，再逐次报出退出原因。本机没有嵌套虚拟化的权限，
 * /dev/kvm 不存在，程序会说明需要什么条件再退出。编译：cc -O2 -o kvm kvm.c */
#define _GNU_SOURCE
#include <fcntl.h>
#include <linux/kvm.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <unistd.h>

/* 客户机代码，实模式，由 objdump -b binary -m i8086 -D 核对过：
 *   mov $0x3f8,%dx   往串口端口写两个字节，每次都是一次 KVM_EXIT_IO
 *   mov $0x41,%al / out %al,(%dx) / mov $0xa,%al / out %al,(%dx)
 *   mov %al,0x8000   写一个没有登记过的客户物理地址，是一次 KVM_EXIT_MMIO
 *   hlt              停机，是一次 KVM_EXIT_HLT */
static const uint8_t guest[] = { 0xba, 0xf8, 0x03, 0xb0, 0x41, 0xee, 0xb0,
                                 0x0a, 0xee, 0xa2, 0x00, 0x80, 0xf4 };

#define GUEST_PA 0x1000
#define GUEST_SZ 0x1000

static const char *reason(uint32_t r) {
  switch (r) {
    case KVM_EXIT_IO: return "KVM_EXIT_IO";
    case KVM_EXIT_MMIO: return "KVM_EXIT_MMIO";
    case KVM_EXIT_HLT: return "KVM_EXIT_HLT";
    case KVM_EXIT_SHUTDOWN: return "KVM_EXIT_SHUTDOWN";
    case KVM_EXIT_FAIL_ENTRY: return "KVM_EXIT_FAIL_ENTRY";
    case KVM_EXIT_INTERNAL_ERROR: return "KVM_EXIT_INTERNAL_ERROR";
    default: return "其他";
  }
}

int main(void) {
  int kvm = open("/dev/kvm", O_RDWR | O_CLOEXEC);
  if (kvm < 0) {
    printf("跳过：打不开 /dev/kvm。需要处理器暴露出虚拟化扩展、内核装上 kvm_intel"
           " 或 kvm_amd 模块，并且本用户在 kvm 组里。\n");
    return 0;
  }
  printf("KVM 接口版本 %d（头文件里的 KVM_API_VERSION 是 %d）\n",
         ioctl(kvm, KVM_GET_API_VERSION, 0), KVM_API_VERSION);

  int vm = ioctl(kvm, KVM_CREATE_VM, 0);         /* 一台虚拟机：一个地址空间加若干虚拟处理器 */
  void *mem = mmap(NULL, GUEST_SZ, PROT_READ | PROT_WRITE,
                   MAP_SHARED | MAP_ANONYMOUS, -1, 0);
  memcpy(mem, guest, sizeof guest);
  /* 把宿主机的这一页登记成客户物理地址 0x1000 那一页，第二级翻译由此建立 */
  struct kvm_userspace_memory_region r = { .slot = 0,
                                           .guest_phys_addr = GUEST_PA,
                                           .memory_size = GUEST_SZ,
                                           .userspace_addr = (uint64_t)mem };
  ioctl(vm, KVM_SET_USER_MEMORY_REGION, &r);

  int vcpu = ioctl(vm, KVM_CREATE_VCPU, 0);
  int len = ioctl(kvm, KVM_GET_VCPU_MMAP_SIZE, 0);
  /* 退出原因和它的参数放在这块与内核共享的内存里，不必再用一次系统调用去取 */
  struct kvm_run *run = mmap(NULL, len, PROT_READ | PROT_WRITE, MAP_SHARED, vcpu, 0);

  struct kvm_sregs sregs;
  ioctl(vcpu, KVM_GET_SREGS, &sregs);
  sregs.cs.base = 0, sregs.cs.selector = 0;      /* 实模式，取指地址就是 rip */
  ioctl(vcpu, KVM_SET_SREGS, &sregs);
  struct kvm_regs regs = { .rip = GUEST_PA, .rflags = 2 };
  ioctl(vcpu, KVM_SET_REGS, &regs);

  for (int n = 1;; n++) {
    ioctl(vcpu, KVM_RUN, 0);                     /* 进入非根模式，直到下一次退出才返回 */
    printf("第 %d 次退出：%s", n, reason(run->exit_reason));
    if (run->exit_reason == KVM_EXIT_IO)
      printf("，端口 0x%x 写入 0x%02x", run->io.port,
             *((uint8_t *)run + run->io.data_offset));
    else if (run->exit_reason == KVM_EXIT_MMIO)
      printf("，客户物理地址 0x%llx", (unsigned long long)run->mmio.phys_addr);
    printf("\n");
    if (run->exit_reason != KVM_EXIT_IO && run->exit_reason != KVM_EXIT_MMIO) break;
  }
  return 0;
}
