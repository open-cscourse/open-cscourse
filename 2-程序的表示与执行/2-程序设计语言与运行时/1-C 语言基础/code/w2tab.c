// 第 2 步：表的定义集中在这个文件里。只给本文件用的东西一律加 static，别人要用的才留在外面。
#include "w2.h"

const char *const wf_key[WF_NKEY] = {          // 外部链接，而且是只读数据
  "the", "of", "and", "to", "that", "pointer", "structure", "compiler",
};
int32_t wf_count[WF_NKEY];                     // 外部链接，静态存储期，启动前自动清零
int wf_verbose = 0;

static size_t wf_len[WF_NKEY];                 // 内部链接：别的源文件看不见这个名字
static long probes;                            // 线性查找至今做过多少次键比较
static int ready;                              // 长度表是否已经填好

static void fill(void) {                       // 内部链接的函数，同样只在本文件内可见
  for (int i = 0; i < WF_NKEY; i++) {
    const char *p = wf_key[i];
    while (*p != '\0') p++;
    wf_len[i] = (size_t)(p - wf_key[i]);
  }
  ready = 1;
}

int wf_lookup(const char *w, size_t len) {
  if (!ready) fill();
  for (int i = 0; i < WF_NKEY; i++) {
    probes++;
    if (wf_len[i] != len) continue;
    size_t j = 0;
    while (j < len && wf_key[i][j] == w[j]) j++;
    if (j == len) return i;
  }
  return -1;
}

long wf_probes(void) { return probes; }
