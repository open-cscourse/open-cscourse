/* 各步共用的驱动程序：生成一组分配序列，交给这一步的分配器跑一遍，核对正确性，
   并报告吞吐、峰值有效载荷、堆的高水位，以及峰值那一刻各项开销的构成。 */
#include "heap.h"
#include <sys/resource.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define NOPS 200000L

static Req   *seq;
static void **slot;          /* id 到指针的映射 */
static size_t *want;         /* id 号块申请了多少字节 */

/* 往块的头尾各 16 个字节里写一个由 id 决定的模式，释放时再核对一遍：谁把同一段内存分给了
   两个块，或者谁把元数据写进了别人的有效载荷，都会在这里暴露出来。只碰头尾是为了不让
   这段核对的访存量盖过分配器本身的开销。 */
#define MARGIN 16
static unsigned char byte_at(size_t i, int id) { return (unsigned char)(id * 31 + i * 7); }

static void paint(unsigned char *p, size_t n, int id) {
  for (size_t i = 0; i < n && i < MARGIN; i++) p[i] = byte_at(i, id);
  for (size_t i = n > MARGIN ? n - MARGIN : MARGIN; i < n; i++) p[i] = byte_at(i, id);
}

static int check(const unsigned char *p, size_t n, int id) {
  for (size_t i = 0; i < n && i < MARGIN; i++) if (p[i] != byte_at(i, id)) return 0;
  for (size_t i = n > MARGIN ? n - MARGIN : MARGIN; i < n; i++)
    if (p[i] != byte_at(i, id)) return 0;
  return 1;
}

int main(int argc, char **argv) {
  al_config(argc, argv);
  heap_init();
  if (al_init() != 0) { fprintf(stderr, "al_init 失败\n"); return 1; }

  seq = malloc(sizeof *seq * (size_t)(NOPS + SEQ_SLOTS));
  long nseq = seq_build(seq, NOPS, 20260101UL);
  long nid = 0;
  for (long i = 0; i < nseq; i++) if (seq[i].op == 0 && seq[i].id + 1 > nid) nid = seq[i].id + 1;
  slot = calloc((size_t)nid, sizeof *slot);
  want = calloc((size_t)nid, sizeof *want);

  size_t payload = 0, blocks = 0, live = 0;
  size_t peak_payload = 0, peak_blocks = 0, peak_live = 0, peak_heap = 0;
  long nmalloc = 0, nfree = 0, bad = 0;
  struct rusage ru0, ru1;
  getrusage(RUSAGE_SELF, &ru0);
  long t0 = now_ns();
  for (long i = 0; i < nseq; i++) {
    int id = seq[i].id;
    if (seq[i].op == 0) {
      size_t n = seq[i].size;
      void *p = al_malloc(n);
      if (p == NULL) { fprintf(stderr, "al_malloc(%zu) 返回 NULL\n", n); return 1; }
      if ((uintptr_t)p % ALIGNMENT != 0) { fprintf(stderr, "返回的地址没有对齐\n"); return 1; }
      paint(p, n, id);
      slot[id] = p; want[id] = n;
      payload += n; blocks += al_block_bytes(p, n); live++;
      nmalloc++;
      if (payload > peak_payload) {
        peak_payload = payload; peak_blocks = blocks; peak_live = live;
        peak_heap = heap_used();
      }
    } else {
      if (!check(slot[id], want[id], id)) bad++;
      payload -= want[id]; blocks -= al_block_bytes(slot[id], want[id]); live--;
      al_free(slot[id]);
      slot[id] = NULL;
      nfree++;
    }
  }
  long t1 = now_ns();
  getrusage(RUSAGE_SELF, &ru1);
  if (peak_heap < heap_used()) peak_heap = heap_used();   /* 堆只增不减，取最终的高水位 */

  double sec = (double)(t1 - t0) / 1e9;
  size_t tag = al_tag * peak_live;                        /* 每块固定的元数据，合起来多大 */
  size_t pad = peak_blocks > peak_payload + tag ? peak_blocks - peak_payload - tag : 0;
  printf("ops=%ld malloc=%ld free=%ld bad=%ld", nseq, nmalloc, nfree, bad);
  printf(" peak_payload=%zu live=%zu blocks=%zu heap=%zu util=%.3f",
         peak_payload, peak_live, peak_blocks, peak_heap,
         (double)peak_payload / (double)peak_heap);
  printf(" tag=%.3f pad=%.3f rest=%.3f",
         (double)tag / (double)peak_heap, (double)pad / (double)peak_heap,
         (double)(peak_heap - peak_blocks) / (double)peak_heap);
  printf(" probes=%ld probes/malloc=%.1f faults=%ld Mops=%.2f", al_probes,
         (double)al_probes / (double)nmalloc, ru1.ru_minflt - ru0.ru_minflt,
         (double)nseq / sec / 1e6);
  al_report();
  printf("\n");
  return bad == 0 ? 0 : 1;
}
