// 写前日志：一次操作要改的几处先成组写进日志区，写一条提交记录，然后才改真正的位置，
// 最后释放日志。第 2、3 步共用这一套。
#ifndef LOG_H
#define LOG_H
#include "cfs.h"

// 日志头占日志区的第一个块。n 非零表示这个事务已经提交，blocks[i] 是第 i 个日志块的归宿。
struct loghdr { uint32_t n, blocks[NLOG - 1]; };

static struct {
  uint32_t n, blk[NLOG - 1];
  uint8_t data[NLOG - 1][BSIZE];          // 提交之前，改过的块只留在内存里
} lg;

static void log_begin(void) { lg.n = 0; }

static void log_write(uint32_t b, const void *buf) {     // 记下“这个块将要变成这样”，先不落盘
  lg.blk[lg.n] = b;
  memcpy(lg.data[lg.n], buf, BSIZE);
  lg.n++;
}

// 提交并装入。order 为 1 是正确的次序，为 0 则把提交记录提前到日志内容之前，用来看会出什么事。
static void log_commit(int order) {
  uint8_t hbuf[BSIZE] = { 0 };
  struct loghdr h = { lg.n, { 0 } };
  for (uint32_t i = 0; i < lg.n; i++) h.blocks[i] = lg.blk[i];
  memcpy(hbuf, &h, sizeof h);
  if (!order) dwrite(sb.logstart, hbuf);                 // 错误的次序：先写提交记录
  for (uint32_t i = 0; i < lg.n; i++) dwrite(sb.logstart + 1 + i, lg.data[i]);
  dflush();                                              // 等日志内容全部落盘
  if (order) dwrite(sb.logstart, hbuf);                  // 提交点：这一次扇区写要么发生要么没有
  dflush();
  for (uint32_t i = 0; i < lg.n; i++) dwrite(lg.blk[i], lg.data[i]);   // 装入真正的位置
  memset(hbuf, 0, sizeof hbuf);
  dwrite(sb.logstart, hbuf);                             // 释放日志
}

// 开机时的恢复：重放已提交的事务，丢弃未提交的。重放多少次结果都一样。
static uint32_t log_recover(void) {
  uint8_t hbuf[BSIZE], buf[BSIZE];
  struct loghdr h;
  dread(sb.logstart, hbuf);
  memcpy(&h, hbuf, sizeof h);
  if (h.n == 0 || h.n > NLOG - 1) return 0;              // 没有提交记录，整个事务当作没发生
  for (uint32_t i = 0; i < h.n; i++) {
    dread(sb.logstart + 1 + i, buf);
    dwrite(h.blocks[i], buf);
  }
  memset(hbuf, 0, sizeof hbuf);
  dwrite(sb.logstart, hbuf);
  return h.n;
}

#endif
