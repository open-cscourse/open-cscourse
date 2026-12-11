// 主机侧的运行时：队列、核函数启动与事件。主机自己不做计算，它只负责把任务放进队列，
// 再在需要结果的地方等队列。实现在 machine.c 里。
#ifndef RUNTIME_H
#define RUNTIME_H
#include "dlp.h"

typedef struct { long done; } Queue;    // 一个队列，记着它上面最后一个任务完成的那一拍
typedef long Notifier;                  // 一个事件，记着队列走到这一点的那一拍

typedef struct { int tasks, cores; } Dim;   // 任务规模，以及本次启动占用的物理核数

Queue *queue_create(void);              // 建一个队列
void queue_sync(Queue *q);              // 等这个队列上的全部任务完成
void launch(void (*kernel)(void *), Dim dim, void *args, Queue *q);   // 异步下发一个核函数
Notifier notifier_place(Queue *q);      // 在队列的当前位置放一个事件
void queue_wait(Queue *q, Notifier ev); // 让这个队列上后续的任务等那个事件
long notifier_elapsed(Notifier a, Notifier b);   // 两个事件之间的周期数
long launch_cycles(void);               // 上一次启动在设备上执行的周期数
#endif
