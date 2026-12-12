// 标量浮点的对照程序。同一个文件编译两次，一次让编译器用 x87 的栈式指令，
// 一次让它用 SSE 的寄存器式指令，再把两份机器码交给解码器去数。
// poly 是一个首尾相接的累加，mix 则逼着编译器同时留住三个中间值。

double poly(double x, const double *a, int n) {
  double s = 0.0;
  for (int i = 0; i < n; i++) s = s * x + a[i];   // 秦九韶算法，一轮一乘一加
  return s;
}

double mix(double a, double b, double c) {
  return (a + b) * (a - c) + (b - c);             // 三个中间值要同时留在手里
}
