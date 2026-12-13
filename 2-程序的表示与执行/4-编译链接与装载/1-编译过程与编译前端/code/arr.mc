# 数组这一步的样例：先用埃拉托色尼筛法筛出 50 以内的素数，再对一个小数组做冒泡排序。
fn main(): int {
  var sieve: [int; 50];
  var i: int;
  var j: int;
  i = 0;
  while (i < 50) {
    sieve[i] = 1;
    i = i + 1;
  }
  i = 2;
  while (i * i < 50) {
    if (sieve[i] == 1) {
      j = i * i;
      while (j < 50) {
        sieve[j] = 0;
        j = j + i;
      }
    }
    i = i + 1;
  }
  i = 2;
  while (i < 50) {
    if (sieve[i] == 1) {
      print(i);
    }
    i = i + 1;
  }

  var a: [int; 8];
  a[0] = 42;
  a[1] = 7;
  a[2] = 19;
  a[3] = 3;
  a[4] = 25;
  a[5] = 11;
  a[6] = 1;
  a[7] = 33;
  i = 0;
  while (i < 8) {
    j = 0;
    while (j < 7 - i) {
      if (a[j] > a[j + 1]) {
        var t: int;
        t = a[j];
        a[j] = a[j + 1];
        a[j + 1] = t;
      }
      j = j + 1;
    }
    i = i + 1;
  }
  i = 0;
  while (i < 8) {
    print(a[i]);
    i = i + 1;
  }
  return 0;
}
