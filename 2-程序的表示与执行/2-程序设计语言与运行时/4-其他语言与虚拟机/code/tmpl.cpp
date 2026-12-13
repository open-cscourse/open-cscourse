// C++：模板的编译期代价。同一份源码按 -DNT=1 和 -DNT=6 编两遍，比较目标文件里
// 代码段的大小，就能看出每多一个类型参数就多生成一份代码。
// 编译：g++ -std=c++20 -O2 -DNT=6 -c tmpl.cpp
#include <algorithm>
#include <cstdio>
#include <vector>

#ifndef NT
#define NT 1
#endif

// 一个函数模板：写一遍，编译器按用到的每个类型各实例化一份机器码。
template <typename T>
__attribute__((noinline)) T sum_sorted(std::vector<T> v) {
  std::sort(v.begin(), v.end());
  T t = T();
  for (const T &x : v) t = t + x;
  return t;
}

template <typename T>
static double one(int n) {
  std::vector<T> v;
  for (int i = 0; i < n; i++) v.push_back(static_cast<T>((i * 37) % 101));
  return static_cast<double>(sum_sorted(v));
}

int main() {
  double s = one<int>(1000);
#if NT >= 2
  s += one<long>(1000);
  s += one<long long>(1000);
  s += one<unsigned>(1000);
  s += one<float>(1000);
  s += one<double>(1000);
#endif
  std::printf("tmpl NT=%d sum=%.0f\n", NT, s);
  return 0;
}
