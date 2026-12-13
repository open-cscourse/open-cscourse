/* 第 2 步：一次搬一大片。给 virtio 块设备下发一条描述符链，设备自己读写内存，
   处理器只下命令与收完成通知。量出驱动自己花掉的拍数，它与搬运的字节数无关。 */
#include "dev.h"
#include "virtio.h"

extern char _dma_start[];

static struct vdev dev;
static volatile u64 done, irqs, handler_cyc;

static void intr_on(void) {
  *PLIC_PRIO(dev.irq) = 1;
  *PLIC_THRESH(PLIC_CTX_M0) = 0;
  *PLIC_ENABLE(PLIC_CTX_M0) |= 1u << dev.irq;
  CSRS(mie, MIE_MEIE);
  CSRS(mstatus, MSTATUS_MIE);
}

void trap_handler(void) {
  u64 t0 = CSRR(cycle);
  u32 irq = *PLIC_CLAIM(PLIC_CTX_M0);
  if (irq == (u32)dev.irq) { irqs++; if (virtio_reap(&dev, 0)) done = 1; }
  *PLIC_CLAIM(PLIC_CTX_M0) = irq;
  handler_cyc += CSRR(cycle) - t0;
}

int kmain(void) {
  uart_init();
  if (!virtio_find(&dev)) { print("八个槽位里没有块设备\n"); halt(1); }
  virtio_setup(&dev);
  print("块设备在槽位 %d，基地址 %p，中断号 %d，容量 %lu 个扇区共 %lu MiB\n",
        dev.slot, (u64)dev.base, dev.irq, dev.capacity, dev.capacity * 512 / 1048576);
  print("队列最多 %u 项，本驱动用 %u 项；描述符表 %p，可用环 %p，已用环 %p\n",
        *(volatile u32 *)(dev.base + V_QUEUE_NUM_MAX), (u32)VQ_SIZE,
        (u64)dev.desc, (u64)dev.avail, (u64)dev.used);

  char *p = _dma_start + 1024;
  struct blk_req *hdr = (struct blk_req *)p;
  u8 *buf = (u8 *)(p + 64), *status = (u8 *)(p + 64 + 4096);

  /* 一条请求的细节：三个描述符，头部由设备读，数据与状态由设备写。 */
  *hdr = (struct blk_req){ BLK_T_IN, 0, 0 };
  u64 c0 = CSRR(cycle);
  virtio_submit(&dev, hdr, buf, 4096, status);
  u64 c1 = CSRR(cycle);
  u32 got = 0;
  while (!virtio_pending(&dev));                 /* 等设备做完，这一段不算驱动的开销 */
  u64 c2 = CSRR(cycle);
  virtio_reap(&dev, &got);
  u64 c3 = CSRR(cycle);
  print("下发一条请求占 %lu 拍：描述符 0 是 %u 字节的头部，1 是 %u 字节的数据，2 是 1 字节的状态\n",
        c1 - c0, (u32)sizeof *hdr, 4096u);
  print("回收占 %lu 拍：状态字节 %u，已用环记下设备写了 %u 字节，两个环的 idx 都是 %u\n",
        c3 - c2, (u32)*status, got, (u32)*(volatile u16 *)&dev.used->idx);

  /* 64 条请求，只累计驱动自己占用的拍数：下发的那一段，加上收到完成之后回收的那一段，
     中间等设备的时间不算在内，因为那段时间处理器可以去做别的事。 */
  u64 n = 64, drv = 0;
  dev.kicks = dev.descs_used = dev.bytes = 0;
  for (u64 i = 0; i < n; i++) {
    *hdr = (struct blk_req){ BLK_T_IN, 0, i };
    u64 t0 = CSRR(cycle);
    virtio_submit(&dev, hdr, buf, 4096, status);
    drv += CSRR(cycle) - t0;
    while (!virtio_pending(&dev));                 /* 等设备，这一段不计入驱动开销 */
    t0 = CSRR(cycle);
    virtio_reap(&dev, 0);
    drv += CSRR(cycle) - t0;
  }
  print("轮询式等完成：%lu 条请求搬 %lu 字节，驱动自己占 %lu 拍，每条 %lu 拍\n",
        n, dev.bytes, drv, drv / n);
  print("通知 %lu 次，下发描述符 %lu 个，每字节 %lu 拍的千分之 %lu\n",
        dev.kicks, dev.descs_used, drv / dev.bytes, drv * 1000 / dev.bytes % 1000);

  /* 同样 64 条请求，改成等中断。驱动的活多出认领与完成两次寄存器访问，
     换来的是等待的那段时间处理器可以拿去做别的事。 */
  intr_on();
  dev.kicks = dev.descs_used = dev.bytes = 0;
  u64 drv2 = 0;
  for (u64 i = 0; i < n; i++) {
    done = 0;
    *hdr = (struct blk_req){ BLK_T_IN, 0, i };
    u64 t0 = CSRR(cycle);
    virtio_submit(&dev, hdr, buf, 4096, status);
    drv2 += CSRR(cycle) - t0;
    while (!done);
  }
  print("中断式等完成：%lu 条请求，下发占 %lu 拍，处理函数共占 %lu 拍，中断 %lu 次\n",
        n, drv2, handler_cyc, irqs);
  print("每条请求的驱动开销从 %lu 拍变成 %lu 拍，多出来的是进出中断的固定开销\n",
        drv / n, (drv2 + handler_cyc) / n);
  halt(0);
  return 0;
}
