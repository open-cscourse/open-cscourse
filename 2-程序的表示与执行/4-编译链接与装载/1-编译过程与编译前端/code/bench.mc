# 一个够重的负载，用来和 C 版本比运行时间：第 32 个斐波那契数，递归地算。
fn fib(n: int): int {
  if (n < 2) {
    return n;
  }
  return fib(n - 1) + fib(n - 2);
}

fn main(): int {
  print(fib(32));
  return 0;
}
