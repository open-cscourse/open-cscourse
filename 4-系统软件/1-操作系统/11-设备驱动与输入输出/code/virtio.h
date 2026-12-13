/* 一个最小的 virtio 块设备驱动。寄存器偏移、设备状态位、分离式虚拟队列的三张表
   与块设备请求的格式都取自 Virtio 规范 1.2 的第 4.2.2、2.1、2.7 与 5.2 节。 */
#ifndef VIRTIO_H
#define VIRTIO_H
#include "platform.h"

/* MMIO 传输层的寄存器偏移，规范第 4.2.2 节的表。 */
enum {
  V_MAGIC = 0x000, V_VERSION = 0x004, V_DEVICE_ID = 0x008,
  V_DEV_FEAT = 0x010, V_DEV_FEAT_SEL = 0x014,
  V_DRV_FEAT = 0x020, V_DRV_FEAT_SEL = 0x024,
  V_QUEUE_SEL = 0x030, V_QUEUE_NUM_MAX = 0x034, V_QUEUE_NUM = 0x038,
  V_QUEUE_READY = 0x044, V_QUEUE_NOTIFY = 0x050,
  V_INTR_STATUS = 0x060, V_INTR_ACK = 0x064, V_STATUS = 0x070,
  V_DESC_LO = 0x080, V_DESC_HI = 0x084,
  V_DRIVER_LO = 0x090, V_DRIVER_HI = 0x094,
  V_DEVICE_LO = 0x0a0, V_DEVICE_HI = 0x0a4,
  V_CONFIG = 0x100,
};
#define V_MAGIC_VALUE 0x74726976U         /* 小端的 "virt" */

/* 设备状态字的各位，规范第 2.1 节。 */
enum { S_ACK = 1, S_DRIVER = 2, S_DRIVER_OK = 4, S_FEATURES_OK = 8 };
#define F_VERSION_1 32                    /* 第 32 位：按 1.0 以后的规范工作 */

#define VQ_SIZE 8                         /* 这台机器的队列只需要这么深 */

/* 分离式虚拟队列的三张表，规范第 2.7 节。描述符表 16 字节对齐、
   可用环 2 字节对齐、已用环 4 字节对齐，三者各自的长度也由规范给定。 */
struct vq_desc { u64 addr; u32 len; u16 flags; u16 next; };
enum { D_NEXT = 1, D_WRITE = 2 };         /* 续下一个描述符；这一段由设备写入 */

struct vq_avail { u16 flags; u16 idx; u16 ring[VQ_SIZE]; u16 used_event; };
struct vq_used_elem { u32 id; u32 len; };
struct vq_used { u16 flags; u16 idx; struct vq_used_elem ring[VQ_SIZE]; u16 avail_event; };

/* 块设备的请求，规范第 5.2 节：头部、数据、状态三段，sector 以 512 字节为单位。 */
struct blk_req { u32 type; u32 reserved; u64 sector; };
enum { BLK_T_IN = 0, BLK_T_OUT = 1 };
enum { BLK_S_OK = 0 };

struct vdev {
  volatile u8 *base;
  int slot, irq;
  u64 capacity;                           /* 配置空间开头的扇区数 */
  struct vq_desc *desc;
  struct vq_avail *avail;
  struct vq_used *used;
  u16 used_seen;                          /* 已经回收到的已用环下标 */
  u64 descs_used, kicks, bytes;           /* 下发过的描述符、通知次数、搬运的字节数 */
};

int  virtio_find(struct vdev *d);                       /* 在八个槽位里找块设备 */
void virtio_setup(struct vdev *d);                      /* 走完规范规定的初始化次序 */
void virtio_submit(struct vdev *d, struct blk_req *h, void *buf, u32 len, u8 *st);
int  virtio_reap(struct vdev *d, u32 *len);             /* 回收一个已完成的请求 */

/* 已用环的 idx 是设备写的，读它必须按 volatile 读，否则编译器会把它提到循环外面，
   等待的循环就再也看不到设备的更新。理由与内存映射的设备寄存器完全一样。 */
static inline int virtio_pending(struct vdev *d) {
  return *(volatile u16 *)&d->used->idx != d->used_seen;
}

#endif
