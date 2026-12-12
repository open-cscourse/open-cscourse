# 位、字节与整数

## 同一串字节能是五样东西

<!-- 大纲 数制与信息编码 -->

::: 上下
![](fig/same.svg){width=58%}

```c
  uint32_t u;
  int32_t s;
  float f;
  memcpy(&u, buf, sizeof u);
  memcpy(&s, buf, sizeof s);
  memcpy(&f, buf, sizeof f);
  printf("u32=%u i32=%d f32=%.4g\n", u, s, (double)f);
  printf("latin1=%u,%u,%u,%u\n", buf[0], buf[1], buf[2], buf[3]);
```
:::

机器里只有位，意义全靠约定。同样四个字节，实测按无符号读是 3870144740，按有符号读是 -424822556，按浮点读是 -4.102e+23。

## 十六进制与字符编码也都是约定

::: 上下
![](fig/encode.svg){width=54%}

```c
static int utf8_decode(const unsigned char *p, uint32_t *cp) {
  if (p[0] < 0x80) { *cp = p[0]; return 1; }
  int n = p[0] >= 0xf0 ? 4 : p[0] >= 0xe0 ? 3 : 2;
  uint32_t v = p[0] & (0xffu >> (n + 1));
  for (int i = 1; i < n; i++) v = (v << 6) | (p[i] & 0x3f);
  *cp = v;
  return n;
}
```
:::

十六进制把位按四位一组改写，一位算术也不做。UTF-8 让字节数随码位变化，实测 `e4 b8 ad` 解出 `U+4E2D`，正是汉字“中”。

## 字长与字节序

<!-- 大纲 字长、字节序与对齐 -->

::: 上下
![](fig/endian.svg){width=48%}

```c
static void put_be32(unsigned char *p, uint32_t v) {
  p[0] = (unsigned char)(v >> 24);
  p[1] = (unsigned char)(v >> 16);
  p[2] = (unsigned char)(v >> 8);
  p[3] = (unsigned char)v;
}

/* 按大端次序读回来。这两个函数都只做移位和按位或，与本机字节序无关。 */
static uint32_t get_be32(const unsigned char *p) {
  return (uint32_t)p[0] << 24 | (uint32_t)p[1] << 16 | (uint32_t)p[2] << 8 | p[3];
}
```
:::

实测本机是小端。照搬内存的四个字节发出去，大端的收方把长度 1 读成了 16777216；只做移位和按位或的这两个函数则两端一致。

## 对齐与结构体里的填充

::: 上下
![](fig/align.svg){width=62%}

```c
struct ab {
  char a;
  int b;
  char c;
};

/* 同样三个字段，把两个 char 并在一起，中间那段填充就没有了。 */
struct ba {
  char a;
  char c;
  int b;
};
```
:::

实测上面那个结构体占 12 字节，下面那个占 8 字节，差的全是填充。一百万个元素的数组上，这是 4 MB。

## 补码把最高位的权重改成负的

<!-- 大纲 整数编码与类型转换 -->

::: 上下
![](fig/twos.svg){width=56%}

```c
void adder_score(const struct coding *c, long *total, long *good) {
  *total = 0;
  *good = 0;
  for (int x = c->lo; x <= c->hi; x++)
    for (int y = c->lo; y <= c->hi; y++) {
      int s = x + y;
      if (s < c->lo || s > c->hi) continue; /* 和超出范围的不算，那是溢出 */
      (*total)++;
      /* 朴素的加法器把两个位模式当成无符号数相加，进位扔掉。 */
      unsigned char got = (unsigned char)((c->enc(x) + c->enc(y)) & 0xff);
      if (c->dec(got) == s) (*good)++;
    }
}
```
:::

拿同一个二进制加法器去跑三种编码，实测补码在 49152 对里全对，反码只对了一半，原码不到两成。一套加法电路就能服务两种类型。

## 有符号与无符号混在一起

::: 上下
![](fig/convert.svg){width=50%}

```c
static int has_two_more(size_t n, size_t i) {
  return i < n - 2;
}
```
:::

通常算术转换把有符号的那个转成无符号，位模式一个也不动。实测 `has_two_more(1, 0)` 返回 1，而数组里只剩一个元素。

## 回绕是良定义的，溢出不是

<!-- 大纲 整数运算与溢出 -->

::: 上下
![](fig/overflow.svg){width=48%}

```c
int plus1_greater(int x) {
  return x + 1 > x;
}
```

```c
int bad_overflow_check(int a, int b) {
  return a + b < a;
}

/* 正确的写法在相加之前判断，任何一步都不会越界。 */
int good_overflow_check(int a, int b) {
  return (b > 0 && a > INT_MAX - b) || (b < 0 && a < INT_MIN - b);
}
```
:::

无符号按模回绕是标准明文规定的，有符号溢出是未定义行为。实测 `-O0` 下那个比较就已经被折成常量 1，加上 `-fwrapv` 才给出 0。

## 几个常用的位操作技巧

<!-- 大纲 位运算技巧 -->

::: 上下
![](fig/tricks.svg){width=62%}

```c
static uint32_t lowest_one(uint32_t x) {
  return x & (~x + 1u);
}

/* 把最低位的 1 清掉。x - 1 把那一位变成 0、把它下面的 0 全变成 1。 */
static uint32_t clear_lowest(uint32_t x) {
  return x & (x - 1u);
}
```
:::

实测 `0xe6adb8e4` 的最低位 1 是 `00000004`，它一共有 18 个 1。取负和移位都要在无符号类型上做，否则又是一次未定义行为。
