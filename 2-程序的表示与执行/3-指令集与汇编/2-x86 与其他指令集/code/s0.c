// 第 0 步：只认前缀、操作码与立即数三段，够解出 ret、nop、jmp、call 和装常数的 mov。
#include "x86len.h"

static uint8_t attr[256];                        // 一字节操作码的属性表

static int is_prefix(uint8_t b) {                // 传统前缀，每个一字节，彼此次序不限
  return b == 0xf0 || b == 0xf2 || b == 0xf3 ||  // lock、repne、rep
         b == 0x2e || b == 0x36 || b == 0x3e || b == 0x26 ||   // 段超越
         b == 0x64 || b == 0x65 ||               // fs、gs 段超越
         b == 0x66 || b == 0x67;                 // 操作数宽度、地址宽度
}

static void init(void) {
  // 00 到 3f 是八组算术逻辑指令，每组八种形式：前四种带 ModRM，第五种带 1 字节立即数，
  // 第六种带 4 字节立即数，后两种是段寄存器的压栈与弹栈，在 64 位模式下已经作废。
  for (int i = 0; i < 0x40; i++) {
    int form = i & 7;
    attr[i] = form < 4 ? OPM : form == 4 ? OPI1 : form == 5 ? OPIZ : OPNO;
  }
  for (int i = 0x40; i < 0x50; i++) attr[i] = OPNO;   // 40 到 4f 留到第 2 步再说
  for (int i = 0x50; i < 0x60; i++) attr[i] = 0;      // push、pop，寄存器编号在操作码里
  for (int i = 0x60; i < 0x70; i++) attr[i] = OPNO;
  attr[0x63] = OPM;                                   // movsxd
  attr[0x68] = OPIZ; attr[0x69] = OPM | OPIZ;         // push imm32、imul imm32
  attr[0x6a] = OPI1; attr[0x6b] = OPM | OPI1;
  attr[0x6c] = attr[0x6d] = attr[0x6e] = attr[0x6f] = 0;
  for (int i = 0x70; i < 0x80; i++) attr[i] = OPI1;   // 条件跳转，位移 1 字节
  attr[0x80] = OPM | OPI1; attr[0x81] = OPM | OPIZ;   // 立即数指令组，reg 字段选哪一条
  attr[0x82] = OPNO; attr[0x83] = OPM | OPI1;
  for (int i = 0x84; i < 0x90; i++) attr[i] = OPM;    // test、xchg、mov、lea、pop
  for (int i = 0x90; i < 0xa0; i++) attr[i] = 0;      // nop、xchg rAX、符号扩展、标志位
  attr[0xa0] = attr[0xa1] = attr[0xa2] = attr[0xa3] = OPNO;   // 带 8 字节绝对地址的 mov
  attr[0xa8] = OPI1; attr[0xa9] = OPIZ;               // test AL/rAX
  for (int i = 0xb0; i < 0xb8; i++) attr[i] = OPI1;   // 装一个字节常数
  for (int i = 0xb8; i < 0xc0; i++) attr[i] = OPIV;   // 装一个字、双字或八字节常数
  attr[0xc0] = attr[0xc1] = OPM | OPI1;               // 移位，位数是 1 字节立即数
  attr[0xc2] = OPI2; attr[0xc3] = 0;                  // ret imm16、ret
  attr[0xc4] = attr[0xc5] = OPNO;                     // 64 位模式下这两个是 VEX 前缀
  attr[0xc6] = OPM | OPI1; attr[0xc7] = OPM | OPIZ;   // mov 立即数到 r/m
  attr[0xc8] = OPI3; attr[0xc9] = 0; attr[0xca] = OPI2;
  attr[0xcb] = attr[0xcc] = 0; attr[0xcd] = OPI1; attr[0xce] = OPNO; attr[0xcf] = 0;
  for (int i = 0xd0; i < 0xd8; i++) attr[i] = OPM;    // 移位 1 位或移 cl 位
  attr[0xd4] = attr[0xd5] = attr[0xd6] = OPNO; attr[0xd7] = 0;
  for (int i = 0xd8; i < 0xe0; i++) attr[i] = OPM;    // d8 到 df 是 x87 的八个转义操作码
  for (int i = 0xe0; i < 0xe8; i++) attr[i] = OPI1;   // loop、jrcxz、端口读写
  attr[0xe8] = attr[0xe9] = OPIZ; attr[0xea] = OPNO; attr[0xeb] = OPI1;
  attr[0xec] = attr[0xed] = attr[0xee] = attr[0xef] = 0;
  for (int i = 0xf0; i < 0x100; i++) attr[i] = 0;
  attr[0xf6] = OPM | OPI1; attr[0xf7] = OPM | OPIZ;   // reg 字段为 0 或 1 时才有立即数
  attr[0xfe] = attr[0xff] = OPM;
}

// 操作码可以是 1 到 3 字节。0f 是转义码，0f 38 与 0f 3a 是两个三字节转义。
static int opcode_attr(const uint8_t *p, int n, Inst *o, uint8_t *a) {
  o->op1 = p[0];
  if (p[0] != 0x0f) { *a = attr[p[0]]; return 1; }
  if (n < 2) { o->why = "字节不够，读不到第二个操作码字节"; return 0; }
  o->op2 = p[1];
  if (p[1] == 0x38) { *a = OPM; return 3; }
  if (p[1] == 0x3a) { *a = OPM | OPI1; return 3; }
  *a = two_byte_attr(p[1]);
  return 2;
}

static int imm_len(uint8_t a, int opsz16, int rexw) {
  if (a & OPI1) return 1;
  if (a & OPI2) return 2;
  if (a & OPI3) return 3;
  if (a & OPIV) return rexw ? 8 : opsz16 ? 2 : 4;
  if (a & OPIZ) return opsz16 ? 2 : 4;
  return 0;
}

int ilen(const uint8_t *p, int n, Inst *o) {
  static int inited;
  if (!inited) { init(); inited = 1; }
  memset(o, 0, sizeof *o);
  o->mod = o->reg = o->rm = -1;
  o->why = "";
  int opsz16 = 0;
  while (o->prefix < n && is_prefix(p[o->prefix])) {       // 先把传统前缀数过去
    if (p[o->prefix] == 0x66) opsz16 = 1;
    o->prefix++;
  }
  if (o->prefix >= n) { o->why = "只有前缀，没有操作码"; return 0; }
  uint8_t a = 0;
  o->opcode = opcode_attr(p + o->prefix, n - o->prefix, o, &a);
  if (!o->opcode) return 0;
  if (a & OPNO) { o->why = "这个编码不是 64 位模式下的指令"; return 0; }
  if (a & OPM) { o->why = "这条指令要读 ModRM，第 0 步还不会"; return 0; }
  o->imm = imm_len(a, opsz16, 0);
  o->len = o->prefix + o->opcode + o->imm;
  if (o->len > n) { o->why = "字节不够，立即数读不全"; return 0; }
  return o->len;
}

void summary(void) {}
