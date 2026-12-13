/* 本小节各步共用的小工具：数一段输出产生了多少次 write 系统调用。 */
#ifndef CNT_H
#define CNT_H
#include <stdio.h>

/* 在子进程里执行 body，把它写向标准输出的内容收走，返回这期间 write 系统调用的次数，
   并通过 bytes 返回总字节数。原理见 cnt.c。 */
int count_writes(void (*body)(void), long *bytes);

#endif
