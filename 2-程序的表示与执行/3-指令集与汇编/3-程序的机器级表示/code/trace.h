/* 全节共用的测量仪器：数出一段机器码实际执行了多少条指令，以及每条各执行了多少次。 */
#ifndef TRACE_H
#define TRACE_H

/* 从现在起单步执行，只统计落在 [fn, fn + n) 这个地址区间里的指令 */
void trace_begin(const void *fn, long n);
/* 停止单步，返回区间内一共执行了多少条指令 */
long trace_end(void);
/* 区间起点往后第 off 个字节上那条指令执行了多少次 */
long trace_at(long off);

#endif
