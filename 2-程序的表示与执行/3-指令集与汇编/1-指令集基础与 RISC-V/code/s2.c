// 第 2 步：动态二进制翻译。把一段 tCISC 程序翻译成本机指令，再交给第 0 步那个解释器执行。
#include "tcisc.h"

static uint32_t src[MEMWORDS];         // 源程序，翻译之前先从存储器里取出来
static int map[1024];                  // 源程序的字节地址到翻译出来的第几条本机指令
static int out, final_pass;            // 已经生成了多少条本机指令，以及是不是最后一遍
static long nsrc, srcbytes;            // 源程序有多少条指令、多少字节

// 本机指令的几种编码。字段的位置与 RV32I 一致，六种格式在本小节最后一节给出。
static uint32_t rv_r(int f7, int rs2, int rs1, int rd) {
  return (uint32_t)f7 << 25 | (uint32_t)rs2 << 20 | (uint32_t)rs1 << 15 | (uint32_t)rd << 7 | 0x33;
}
static uint32_t rv_i(int imm, int rs1, int f3, int rd, int op) {
  return (uint32_t)(imm & 0xfff) << 20 | (uint32_t)rs1 << 15 | (uint32_t)f3 << 12 |
         (uint32_t)rd << 7 | (uint32_t)op;
}
static uint32_t rv_sw(int rs2, int imm, int rs1) {
  return (uint32_t)(imm >> 5 & 0x7f) << 25 | (uint32_t)rs2 << 20 | (uint32_t)rs1 << 15 |
         2u << 12 | (uint32_t)(imm & 0x1f) << 7 | 0x23;
}
static uint32_t rv_bne(int rs1, int rs2, int off) {
  return (uint32_t)(off >> 12 & 1) << 31 | (uint32_t)(off >> 5 & 0x3f) << 25 |
         (uint32_t)rs2 << 20 | (uint32_t)rs1 << 15 | 1u << 12 |
         (uint32_t)(off >> 1 & 0xf) << 8 | (uint32_t)(off >> 11 & 1) << 7 | 0x63;
}
#define RV_ADD(rd, a, b)  rv_r(0, b, a, rd)
#define RV_ADDI(rd, a, i) rv_i(i, a, 0, rd, 0x13)
#define RV_LW(rd, i, a)   rv_i(i, a, 2, rd, 0x03)
#define RV_LUI(rd, i)     ((uint32_t)((i) & 0xfffff) << 12 | (uint32_t)(rd) << 7 | 0x37)

static void emit(uint32_t inst) {      // 生成一条本机指令，第一遍只数数不写进存储器
  if (final_pass) MEM((uint32_t)out * 4) = inst;
  out++;
}

static int fits12(int32_t v) { return v >= -2048 && v < 2048; }   // 装得进 12 位的立即数吗

// 把一个常数装进寄存器。12 位装不下时要两条指令，而且低 12 位按补码解释，
// 它为负时高 20 位要先加 1，这正是汇编器的 li 伪指令替程序员处理掉的那件事。
static void emit_li(int rd, int32_t v) {
  if (fits12(v)) { emit(RV_ADDI(rd, 0, v)); return; }
  int lo = v & 0xfff, hi = (v - (lo & 0x800 ? lo - 0x1000 : lo)) >> 12;
  emit(RV_LUI(rd, hi));
  if (lo) emit(RV_ADDI(rd, rd, lo));
}

// 翻译一遍。每条 tCISC 指令展开成若干条本机指令，展开的条数就是它的复杂程度。
static void translate(void) {
  uint32_t at = 0;
  for (out = 0;;) {
    TC t = tc_decode(src, at);
    map[at] = out;                     // 记下这条源指令翻译到了哪里，分支要用
    if (!final_pass) { nsrc++; srcbytes += t.len; }
    int r = TC_REG(t.r), b = TC_REG(t.b);
    switch (t.op) {
      case TC_LDI:                                           // 装入常数，装不下就用两条
        emit_li(r, t.d);
        break;
      case TC_ADDP:                                          // 自增寻址的加法要三条
        emit(RV_LW(5, 0, b));
        emit(RV_ADD(r, r, 5));
        emit(RV_ADDI(b, b, 4));
        break;
      case TC_ADDX:                                      // 基址加变址加偏移的加法至少五条
        emit(RV_ADD(5, TC_REG(t.i), TC_REG(t.i)));           // 变址乘 2
        emit(RV_ADD(5, 5, 5));                               // 再乘 2，一共乘 4
        emit(RV_ADD(5, 5, b));                               // 加上基址
        if (fits12(t.d)) emit(RV_LW(6, t.d, 5));         // 偏移装得进 12 位就自己带
        else {                                           // 装不下就另外凑出来
          emit_li(6, t.d);
          emit(RV_ADD(5, 5, 6));
          emit(RV_LW(6, 0, 5));
        }
        emit(RV_ADD(r, r, 6));
        break;
      case TC_ST:                                            // 存储只要一条
        emit(rv_sw(r, t.d, b));
        break;
      case TC_DBNZ:                                          // 减一再判断要两条
        emit(RV_ADDI(r, r, -1));
        emit(rv_bne(r, 0, (map[at + (uint32_t)t.d] - out) * 4));
        break;
      default:                                               // 停机就是原地打转
        emit(0x00000063);                                    // beq x0, x0, 0 的编码
        return;
    }
    at += (uint32_t)t.len;
  }
}

void setup(void) {
  for (int i = 0; i < nprog; i++) { src[i] = mem[i]; mem[i] = 0; }   // 源程序挪到一边
  translate();                         // 第一遍只为算出每条源指令落在哪里
  final_pass = 1;
  translate();                         // 第二遍真正写进存储器，分支的偏移这时才算得出来
}

void step(void) {                      // 执行用的还是第 0 步那个解释器
  uint32_t inst = MEM(pc);
  uint32_t op = BITS(inst, 6, 0), f3 = BITS(inst, 14, 12);
  uint32_t rd = BITS(inst, 11, 7), rs1 = BITS(inst, 19, 15), rs2 = BITS(inst, 24, 20);
  uint32_t a = x[rs1], b = x[rs2];
  int32_t immI = SEXT(BITS(inst, 31, 20), 12);
  int32_t immS = SEXT(BITS(inst, 31, 25) << 5 | rd, 12);
  int32_t immB = SEXT(BITS(inst, 31, 31) << 12 | BITS(inst, 7, 7) << 11 |
                      BITS(inst, 30, 25) << 5 | BITS(inst, 11, 8) << 1, 13);
  uint32_t immU = inst & 0xfffff000;
  uint32_t here = pc;
  pc = here + 4;
  switch (op) {
    case 0x33: if (rd) x[rd] = BITS(inst, 30, 30) ? a - b : a + b; break;
    case 0x13: if (rd) x[rd] = a + immI; break;
    case 0x37: if (rd) x[rd] = immU; break;
    case 0x03: if (rd) x[rd] = MEM(a + immI); break;
    case 0x23: MEM(a + immS) = b; break;
    case 0x63: if (f3 ? a != b : a == b) pc = here + immB; break;
    default: stop = 1; why = "illegal";
  }
}

void dump(void) {
  printf(" src=%ld srcbytes=%ld out=%d outbytes=%d", nsrc, srcbytes, out, out * 4);
}
