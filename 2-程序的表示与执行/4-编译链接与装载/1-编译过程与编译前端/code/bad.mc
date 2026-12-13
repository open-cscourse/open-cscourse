# 一个语法完全合法、语义一处不对的程序，用来看编译器能报出哪几条诊断。
# 语法分析器对它毫无怨言，下面这六处全部要到语义分析才查得出来。

fn add(a: int, b: int): int {
  return a + b;
}

fn main(): int {
  var n: int;
  var flag: bool;
  n = 3;
  flag = n < 10;
  n = total + 1;              # total 从来没有声明过
  if (n) {                    # 条件要 bool，这里是 int
    print(flag);              # print 要 int，这里是 bool
  }
  n = add(1);                 # add 要两个参数
  n = flag + 1;               # bool 不能参加加法
  var n: bool;                # 同一个块里把 n 声明了第二次
  return 0;
}
