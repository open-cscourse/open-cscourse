/* 第 2 步：字段的次序决定结构体有多大，因为编译器要在中间补填充字节。 */
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include "show.h"

/* 三个字段按声明次序占据地址递增的位置。int 要落在 4 的倍数上，所以 a 的
   后面补 3 个字节；末尾还要补 3 个，好让数组里下一个元素也对齐。 */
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

/* 关掉填充，结构体缩到字段大小之和，代价是 b 不再落在 4 的倍数上。 */
struct __attribute__((packed)) pk {
  char a;
  int b;
  char c;
};

int main(void) {
  printf("ab size=%zu align=%zu off=%zu,%zu,%zu\n", sizeof(struct ab), _Alignof(struct ab),
         offsetof(struct ab, a), offsetof(struct ab, b), offsetof(struct ab, c));
  printf("ba size=%zu align=%zu off=%zu,%zu,%zu\n", sizeof(struct ba), _Alignof(struct ba),
         offsetof(struct ba, a), offsetof(struct ba, c), offsetof(struct ba, b));
  printf("pk size=%zu align=%zu off=%zu,%zu,%zu\n", sizeof(struct pk), _Alignof(struct pk),
         offsetof(struct pk, a), offsetof(struct pk, b), offsetof(struct pk, c));

  /* 填充字节的值是未指定的，所以把两个字段相同的 struct ab 逐字节比较并不可靠。
     这里先整个清零再赋值，让打印出来的那三个 cc 一眼能认出是填充。 */
  struct ab v;
  memset(&v, 0xcc, sizeof v);
  v.a = 0x11;
  v.b = 0x22222222;
  v.c = 0x33;
  printf("ab bytes=");
  show_bytes(&v, sizeof v);
  printf("\n");

  /* 一百万个元素的数组上，这 4 个字节是实打实的内存。 */
  printf("array ab=%zu ba=%zu saved=%zu\n", 1000000 * sizeof(struct ab),
         1000000 * sizeof(struct ba), 1000000 * (sizeof(struct ab) - sizeof(struct ba)));

  /* 从没有对齐的地址上取一个 int。memcpy 这条路在任何平台上都合法。 */
  struct pk p;
  memset(&p, 0, sizeof p);
  p.b = 0x44444444;
  int got;
  memcpy(&got, (const unsigned char *)&p + offsetof(struct pk, b), sizeof got);
  printf("packed_b=%08x\n", (unsigned)got);

  /* 换成把那个地址转成 int * 再解引用。x86-64 的硬件做得到，C 标准却说
     转换结果没有对齐到目标类型就是未定义行为。 */
  const int *bad = (const int *)((const unsigned char *)&p + offsetof(struct pk, b));
  printf("deref=%08x\n", (unsigned)*bad);
  return 0;
}
