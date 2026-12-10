// 3.2.1 的 s2.c 里寄存器堆的行为：两个读口，以及 x0 恒为 0 的写口。
// 每行标准输入是一个周期的 rs1 rs2 rd we data，输出这个周期两个读口读到的值。
#include <stdint.h>
#include <stdio.h>

uint32_t x[32];

int main(void) {
  unsigned rs1, rs2, rd, we;
  uint32_t data;
  while (scanf("%u %u %u %u %x", &rs1, &rs2, &rd, &we, &data) == 5) {
    uint32_t a = x[rs1], b = x[rs2];   // 寄存器堆的两个读口
    if (we && rd != 0) x[rd] = data;   // 寄存器堆的写口；x0 恒为 0
    printf("%x %x\n", a, b);
  }
  return 0;
}
