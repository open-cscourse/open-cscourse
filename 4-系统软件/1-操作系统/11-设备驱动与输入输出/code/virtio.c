/* virtio 块设备驱动的实现。处理器只负责把描述符链挂进可用环再敲一下门铃，
   搬数据这件事由设备自己读写内存完成。 */
#include "virtio.h"

extern char _dma_start[];
#define FENCE() __asm__ volatile ("fence rw, rw" ::: "memory")

static u32 rd(struct vdev *d, int off) { return *(volatile u32 *)(d->base + off); }
static void wr(struct vdev *d, int off, u32 v) { *(volatile u32 *)(d->base + off) = v; }

/* 八个 virtio_mmio 槽位里哪一个插着块设备，要读寄存器问出来：
   魔数对上、版本是 2、设备号是 2 才是块设备。空槽位的设备号是 0。 */
int virtio_find(struct vdev *d) {
  for (int s = 0; s < 8; s++) {
    d->base = (volatile u8 *)(0x10001000UL + 0x1000UL * s);
    if (rd(d, V_MAGIC) == V_MAGIC_VALUE && rd(d, V_VERSION) == 2 && rd(d, V_DEVICE_ID) == 2) {
      d->slot = s;
      d->irq = s + 1;
      return 1;
    }
  }
  return 0;
}

void virtio_setup(struct vdev *d) {
  wr(d, V_STATUS, 0);                                   /* 复位 */
  wr(d, V_STATUS, S_ACK);                               /* 认出这是个 virtio 设备 */
  wr(d, V_STATUS, S_ACK | S_DRIVER);                    /* 有驱动愿意接管它 */
  wr(d, V_DRV_FEAT_SEL, 1);                             /* 第 32 位在第 1 组的第 0 位 */
  wr(d, V_DRV_FEAT, 1u << (F_VERSION_1 - 32));
  wr(d, V_DRV_FEAT_SEL, 0);
  wr(d, V_DRV_FEAT, 0);
  wr(d, V_STATUS, S_ACK | S_DRIVER | S_FEATURES_OK);
  if (!(rd(d, V_STATUS) & S_FEATURES_OK)) halt(2);      /* 设备不接受这组特性 */

  char *p = _dma_start;                                 /* 三张表按规范要求的对齐摆开 */
  d->desc = (struct vq_desc *)p;        p += 256;
  d->avail = (struct vq_avail *)p;      p += 256;
  d->used = (struct vq_used *)p;
  wr(d, V_QUEUE_SEL, 0);
  wr(d, V_QUEUE_NUM, VQ_SIZE);
  wr(d, V_DESC_LO, (u32)(u64)d->desc);   wr(d, V_DESC_HI, (u32)((u64)d->desc >> 32));
  wr(d, V_DRIVER_LO, (u32)(u64)d->avail); wr(d, V_DRIVER_HI, (u32)((u64)d->avail >> 32));
  wr(d, V_DEVICE_LO, (u32)(u64)d->used);  wr(d, V_DEVICE_HI, (u32)((u64)d->used >> 32));
  wr(d, V_QUEUE_READY, 1);
  wr(d, V_STATUS, S_ACK | S_DRIVER | S_FEATURES_OK | S_DRIVER_OK);
  d->capacity = *(volatile u64 *)(d->base + V_CONFIG);
  d->used_seen = 0;
}

/* 下发一次请求：三个描述符串成一条链，头部与状态字节分开是因为前者由设备读、
   后者由设备写，而一个描述符只能是其中一种。 */
void virtio_submit(struct vdev *d, struct blk_req *h, void *buf, u32 len, u8 *st) {
  d->desc[0] = (struct vq_desc){ (u64)h, sizeof *h, D_NEXT, 1 };
  d->desc[1] = (struct vq_desc){ (u64)buf, len,
                                 (u16)(D_NEXT | (h->type == BLK_T_IN ? D_WRITE : 0)), 2 };
  d->desc[2] = (struct vq_desc){ (u64)st, 1, D_WRITE, 0 };
  *st = 0xff;
  d->avail->ring[d->avail->idx % VQ_SIZE] = 0;          /* 链头的描述符号 */
  FENCE();                                              /* 设备看见新的 idx 之前要先看见环里的内容 */
  d->avail->idx++;
  FENCE();
  wr(d, V_QUEUE_NOTIFY, 0);                             /* 敲门铃 */
  d->descs_used += 3;
  d->kicks++;
  d->bytes += len;
}

/* 回收：已用环的 idx 往前走了就说明有请求做完了。返回 0 表示还没有。 */
int virtio_reap(struct vdev *d, u32 *len) {
  if (d->used->idx == d->used_seen) return 0;
  FENCE();
  struct vq_used_elem *e = &d->used->ring[d->used_seen % VQ_SIZE];
  if (len) *len = e->len;
  d->used_seen++;
  wr(d, V_INTR_ACK, rd(d, V_INTR_STATUS));
  return 1;
}
