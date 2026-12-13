# 本小节那门小语言的样例程序：递归的阶乘与斐波那契，再加一个迭代的版本。
# 注释从 # 到行尾。所有的量都是 64 位有符号整数。

fn fact(n: int): int {
  if (n < 2) {
    return 1;
  }
  return n * fact(n - 1);
}

fn fib(n: int): int {
  if (n < 2) {
    return n;
  }
  return fib(n - 1) + fib(n - 2);
}

fn fib_iter(n: int): int {
  var a: int;
  var b: int;
  var i: int;
  a = 0;
  b = 1;
  i = 0;
  while (i < n) {
    var t: int;
    t = a + b;
    a = b;
    b = t;
    i = i + 1;
  }
  return a;
}

fn gcd(a: int, b: int): int {
  while (b != 0) {
    var t: int;
    t = b;
    b = a % b;
    a = t;
  }
  return a;
}

fn main(): int {
  var i: int;
  i = 0;
  while (i < 10) {
    print(fact(i));
    i = i + 1;
  }
  i = 0;
  while (i < 20) {
    print(fib(i) - fib_iter(i));
    i = i + 1;
  }
  print(gcd(1071, 462));
  print(2 + 3 * 4 - 10 / 5);
  return 0;
}
