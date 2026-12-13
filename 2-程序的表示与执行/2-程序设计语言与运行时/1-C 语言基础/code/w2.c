// 第 2 步的主程序：表挪到了 w2tab.c，这里只管读入和报告。
// 编译运行：cc -std=c11 -O2 -o w2 w2.c w2tab.c dev.c && ./w2 < 文本
#include <stdio.h>
#include "w2.h"

static char word[WF_WMAX];                     // 内部链接，静态存储期，启动前自动清零
static long long words;

static void report(const char *tag) {
  static int shown;                            // 局部静态：离开函数也不消失，只初始化一次
  if (!shown++) printf("report#%d ", shown);   // 所以表头只在第一次调用时打印
  printf("%s words=%lld probes=%ld\n", tag, words, wf_probes());
}

int main(int argc, char **argv) {
  wf_verbose = argc > 1 && argv[1][0] == 'v';  // 定义在另一个源文件里的变量，这里直接改
  size_t len = 0;
  for (;;) {
    int c = getchar();
    if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')) {
      if (len + 1 < sizeof word) word[len++] = (char)(c | 0x20);
    } else {
      if (len > 0) {
        word[len] = '\0';
        words++;
        int i = wf_lookup(word, len);
        if (i >= 0) wf_count[i]++;
        if (wf_verbose && words % 100000 == 0) report("tick");
        len = 0;
      }
      if (c == EOF) break;
    }
  }
  report("done");
  for (int i = 0; i < WF_NKEY; i++) printf("%s=%ld ", wf_key[i], (long)wf_count[i]);

  // const 限定紧挨着它左边的东西，左边没有东西时限定右边的类型。从名字往左读最清楚。
  const char *p1 = wf_key[0];                  // p1 指向只读的字符，p1 自己可以改指别处
  char *const p2 = word;                       // p2 自己只读，它指向的字符可以改
  const char *const p3 = wf_key[0];            // 两样都只读
  p1 = wf_key[1];                              // 改指别处：允许
  p2[0] = 'T';                                 // 改它指向的字符：允许
  printf("\np1=%s p3=%s p2_first=%c same=%d\n", p1, p3, p2[0], p3 == wf_key[0]);
  return 0;
}
