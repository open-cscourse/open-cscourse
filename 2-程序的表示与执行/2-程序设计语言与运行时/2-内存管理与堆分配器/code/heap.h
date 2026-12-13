/* 本小节各步共用的底层设施：一块直接向内核要来的原始内存，一个确定的伪随机数发生器，
   以及由它生成的那一组分配序列。各步的分配器都在这块内存上切块，用同一组序列测量。 */
#ifndef HEAP_H
#define HEAP_H

#include <stddef.h>
#include <stdint.h>

#define ALIGNMENT 16                        /* x86-64 上 malloc 返回的地址要对齐到 16 字节 */
#define RAW_BYTES (1024UL * 1024 * 1024)    /* 一次向内核要下的地址区间，按需触碰物理页 */

void  *heap_init(void);      /* 用 mmap 取得一段匿名映射，返回它的起点 */
void  *heap_sbrk(size_t n);  /* 从这段映射里再切出 n 个字节，语义与 sbrk 相同 */
size_t heap_used(void);      /* 已经切出去的字节数，也就是堆的高水位 */
void  *heap_lo(void);        /* 堆的第一个字节 */
void  *heap_hi(void);        /* 堆当前的末尾，即下一个字节的地址 */
long   now_ns(void);         /* 单调时钟，单位纳秒 */

/* 分配序列里的一条请求：op 为 0 表示分配 size 字节并记为 id 号块，为 1 表示释放 id 号块。 */
typedef struct { int op; int id; size_t size; } Req;

#define SEQ_SLOTS 8192       /* 同时存活的块数上限 */
long seq_build(Req *out, long nops, unsigned long seed);   /* 生成序列，返回条数 */

/* 每一步的分配器都实现这五个函数，main.c 据此驱动它们。 */
int    al_init(void);
void  *al_malloc(size_t n);
void   al_free(void *p);
size_t al_block_bytes(const void *p, size_t req);  /* p 所在块连元数据在内的字节数 */
void   al_config(int argc, char **argv);           /* 读取这一步自己的命令行参数 */
void   al_report(void);                            /* 打印这一步特有的统计量 */

extern long al_probes;        /* 查找空闲块时探查过的块数，各步用同一个计数器 */
extern const size_t al_tag;   /* 每个已分配块固定的元数据字节数 */

#endif
