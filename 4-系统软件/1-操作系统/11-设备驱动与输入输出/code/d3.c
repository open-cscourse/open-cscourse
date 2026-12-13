/* 第 3 步：驱动是什么。把两个设备各自的例程挂进同一张函数指针表，
   上层代码只认这张表，不认设备。字符设备与块设备的差别就写在表的字段里。 */
#include "dev.h"
#include "virtio.h"

extern char _dma_start[];
static struct vdev blk;
static u8 *blkbuf, *blkstat;
static struct blk_req *blkhdr;

/* 一个设备在上层眼里就是这几样：名字、是字符设备还是块设备、读写的粒度，
   以及三个函数指针。函数指针分派的写法见“C 语言基础”小节。 */
struct dev_ops {
  const char *name;
  char kind;                          /* 'c' 是字符设备，'b' 是块设备 */
  u32 grain;                          /* 一次读写的粒度，字符设备是 1 */
  long (*read)(void *dst, u64 off, u32 len);
  long (*write)(const void *src, u64 off, u32 len);
  long (*ioctl)(u32 cmd, u64 arg);
};

enum { IOC_SIZE = 1, IOC_NAME = 2 };  /* 问容量、问型号，都不搬数据 */

/* 串口：没有位置可言，偏移参数被忽略，这正是字符设备的定义。 */
static volatile u8 *uart = (volatile u8 *)UART_BASE;
static long uart_read(void *dst, u64 off, u32 len) {
  (void)off;
  u8 *p = dst;
  u32 n = 0;
  while (n < len && (uart[R_LSR] & LSR_RX_READY)) p[n++] = uart[R_RHR];
  return n;
}
static long uart_write(const void *src, u64 off, u32 len) {
  (void)off;
  const u8 *p = src;
  for (u32 n = 0; n < len; n++) { while (!(uart[R_LSR] & LSR_TX_IDLE)); uart[R_THR] = p[n]; }
  return len;
}
static long uart_ioctl(u32 cmd, u64 arg) {
  (void)arg;
  return cmd == IOC_SIZE ? -1 : (long)UART_CLOCK;   /* 它没有大小，只有一个输入时钟 */
}

/* 块设备：偏移必须是块的整数倍，一次读写一整块。 */
static long blk_read(void *dst, u64 off, u32 len) {
  if (off % 4096 || len != 4096) return -1;
  *blkhdr = (struct blk_req){ BLK_T_IN, 0, off / 512 };
  virtio_submit(&blk, blkhdr, blkbuf, 4096, blkstat);
  while (!virtio_pending(&blk));
  virtio_reap(&blk, 0);
  if (*blkstat != BLK_S_OK) return -1;
  for (u32 i = 0; i < len; i++) ((u8 *)dst)[i] = blkbuf[i];
  return len;
}
static long blk_write(const void *src, u64 off, u32 len) {
  if (off % 4096 || len != 4096) return -1;
  for (u32 i = 0; i < len; i++) blkbuf[i] = ((const u8 *)src)[i];
  *blkhdr = (struct blk_req){ BLK_T_OUT, 0, off / 512 };
  virtio_submit(&blk, blkhdr, blkbuf, 4096, blkstat);
  while (!virtio_pending(&blk));
  virtio_reap(&blk, 0);
  return *blkstat == BLK_S_OK ? (long)len : -1;
}
static long blk_ioctl(u32 cmd, u64 arg) {
  (void)arg;
  return cmd == IOC_SIZE ? (long)(blk.capacity * 512) : 0;
}

/* 空设备：读出来永远是文件结尾，写进去的全部丢掉。它什么硬件也没有，
   却能挂在同一张表上，可见上层认的只是这组函数指针。 */
static long null_read(void *dst, u64 off, u32 len) { (void)dst; (void)off; (void)len; return 0; }
__attribute__((noinline))
static long null_write(const void *src, u64 off, u32 len) { (void)src; (void)off; return len; }
static long null_ioctl(u32 cmd, u64 arg) { (void)cmd; (void)arg; return 0; }

static const struct dev_ops devtab[] = {
  { "console", 'c', 1,    uart_read, uart_write, uart_ioctl },
  { "disk",    'b', 4096, blk_read,  blk_write,  blk_ioctl  },
  { "null",    'c', 1,    null_read, null_write, null_ioctl },
};
enum { NDEV = sizeof devtab / sizeof devtab[0] };

/* 上层代码：它只会查表再间接调用，三个设备各走各的实现，这段代码一个字也不改。 */
static long dev_write(int id, const void *src, u64 off, u32 len) {
  return devtab[id].write(src, off, len);
}

static char page[4096], back[4096];
static volatile long sink;

/* 不用函数指针表的写法：每加一种设备就要在这里多一个分支，而且每次调用都要
   把前面的分支都试一遍。上层代码与设备的种类从此绑死。 */
__attribute__((noinline))
static long by_switch(int id, const void *src, u32 len) {
  if (id == 0) return uart_write(src, 0, len);
  if (id == 1) return blk_write(src, 0, len);
  if (id == 2) return null_write(src, 0, len);
  return -1;
}

int kmain(void) {
  uart_init();
  if (!virtio_find(&blk)) { print("没有块设备\n"); halt(1); }
  virtio_setup(&blk);
  char *p = _dma_start + 1024;
  blkhdr = (struct blk_req *)p;
  blkbuf = (u8 *)(p + 64);
  blkstat = (u8 *)(p + 64 + 4096);

  for (int i = 0; i < NDEV; i++)
    print("%d 号设备 %s，%s，粒度 %u 字节，大小 %ld\n", i, devtab[i].name,
          devtab[i].kind == 'c' ? "字符设备" : "块设备",
          devtab[i].grain, devtab[i].ioctl(IOC_SIZE, 0));

  /* 同一句话经同一个函数写给三个设备。写到控制台的看得见，写到盘上的要读回来才看得见。 */
  const char line[] = "the same three lines of code drive three different devices\n";
  u32 n = 0;
  while (line[n]) n++;
  for (u32 i = 0; i < sizeof page; i++) page[i] = (char)(i < n ? line[i] : 0);

  print("写控制台返回 %ld\n", dev_write(0, line, 0, n));
  print("写空设备返回 %ld\n", dev_write(2, line, 0, n));
  print("写磁盘第 0 块返回 %ld\n", dev_write(1, page, 0, 4096));
  print("把它读回来：%ld 字节，头 %u 个字节 %s\n",
        devtab[1].read(back, 0, 4096), n, back[0] == line[0] && back[n - 1] == line[n - 1] ? "一致" : "对不上");

  /* 接口上的差别：块设备拒绝不对齐的请求，字符设备根本不看偏移。 */
  print("磁盘上读 100 字节返回 %ld，从偏移 1 读一块返回 %ld\n",
        devtab[1].read(back, 0, 100), devtab[1].read(back, 1, 4096));
  print("控制台读 8 字节返回 %ld，从偏移 12345 读 8 字节返回 %ld\n",
        devtab[0].read(back, 0, 8), devtab[0].read(back, 12345, 8));

  /* 分派本身要花多少：查表之后一次间接调用，与一串 if 判断逐个试过去，各一千次。 */
  volatile int which = 2;                      /* 设备号来自运行期，编译器去不掉这次分派 */
  u64 c0 = CSRR(cycle);
  for (int i = 0; i < 1000; i++) sink += devtab[which].write(line, 0, 1);
  u64 c1 = CSRR(cycle);
  for (int i = 0; i < 1000; i++) sink += by_switch(which, line, 1);
  u64 c2 = CSRR(cycle);
  print("一千次查表分派 %lu 拍，一千次逐个判断 %lu 拍\n", c1 - c0, c2 - c1);
  halt(0);
  return 0;
}

void trap_handler(void) { print("第 3 步不开中断\n"); halt(1); }
