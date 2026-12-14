// 同一件事用 C++ 的 std::thread 再写一遍：构造一个 std::thread 对象就启动了一条线程，
// 参数按值复制到新线程里，要传引用必须用 std::ref 包一层，线程对象只能移动不能复制。
// 用法：./cpp [线程数]
#include "par.h"
#include <thread>
#include <vector>

static void chunk(long lo, long hi, long &out) { out = hits(lo, hi); }

int main(int argc, char **argv) {
  int p = argc > 1 ? atoi(argv[1]) : 2;
  double b1 = 1e18, bp = 1e18;
  long s1 = 0, sp = 0;
  for (int r = 0; r < ROUNDS; r++) {
    double t0 = now();
    s1 = hits(0, NBASE);
    double t = now() - t0;
    if (t < b1) b1 = t;
    std::vector<long> part(p, 0);
    std::vector<std::thread> th;
    t0 = now();
    for (int i = 0; i < p; i++)                // emplace_back 把线程对象移动进容器，不复制
      th.emplace_back(chunk, NBASE * i / p, NBASE * (i + 1) / p, std::ref(part[i]));
    for (std::thread &x : th) x.join();        // 每一条都要汇合，否则析构时程序直接终止
    double tp = now() - t0;
    if (tp < bp) bp = tp;
    sp = 0;
    for (long v : part) sp += v;
  }
  printf("p=%d hits=%ld same=%d t1=%.4f tp=%.4f speedup=%.2f\n", p, sp, s1 == sp, b1, bp,
         b1 / bp);
  return 0;
}
