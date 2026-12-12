// 第 4 步：把扫到的指令按操作码分成 x87 的栈式浮点、SSE 的寄存器式浮点与其余三类，
// 并补上 32 位模式与 64 位模式在编码上的差别，用来做浮点与 IA32 两组对照。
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
  for (int i = 0x40; i < 0x50; i++) attr[i] = OPNO;   // 这 16 个编码已被 REX 前缀占去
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

// 32 位模式与 64 位模式的编码差别，都集中在上面那张表里被 64 位模式作废的那些格子上。
// 这里把编译器实际会生成的那些改回去，最要紧的一条是 40 到 4f 在 32 位模式下仍然是
// inc 与 dec，而不是 REX 前缀。远跳转那两个编码带 16 位加 32 位的操作数，仍然不认。
static void init32(void) {
  for (int i = 0x40; i < 0x50; i++) attr[i] = 0;      // inc、dec，寄存器编号在操作码里
  for (int i = 0x06; i < 0x40; i += 8) attr[i] = attr[i + 1] = 0;   // 段寄存器压栈与弹栈
  attr[0x27] = attr[0x2f] = attr[0x37] = attr[0x3f] = 0;            // 十进制调整
  attr[0x60] = attr[0x61] = 0; attr[0x62] = OPM;      // 通用寄存器成组压栈弹栈、bound
  attr[0x82] = OPM | OPI1;                            // 与 80 同义的一个冗余编码
  for (int i = 0xa0; i < 0xa4; i++) attr[i] = OPIZ;   // 带 4 字节绝对地址的 mov
  attr[0xc4] = attr[0xc5] = OPM;                      // les、lds，不是 VEX 前缀
  attr[0xce] = 0; attr[0xd4] = attr[0xd5] = OPI1; attr[0xd6] = 0;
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

// ModRM 与 SIB 一起说明两个操作数在哪里，同时决定后面跟几个字节的位移。
static int addr_len(const uint8_t *p, int n, Inst *o) {
  if (n < 1) { o->why = "字节不够，读不到 ModRM"; return 0; }
  o->modrm = 1;
  o->mod = p[0] >> 6; o->reg = (p[0] >> 3) & 7; o->rm = p[0] & 7;
  if (o->mod == 3) return 1;                   // 两个操作数都在寄存器里，没有 SIB 也没有位移
  if (o->rm == 4) {                            // r/m 取 100 时后面必定跟一个 SIB 字节
    if (n < 2) { o->why = "字节不够，读不到 SIB"; return 0; }
    o->sib = 1;
    if ((p[1] & 7) == 5 && o->mod == 0) o->disp = 4;   // base 取 101 且 mod 为 00 时没有基址
  } else if (o->mod == 0 && o->rm == 5) {
    o->disp = 4;                               // 64 位模式下这个编码是 RIP 相对寻址
  }
  if (o->mod == 1) o->disp = 1;                // mod 为 01 时跟 1 字节位移
  else if (o->mod == 2) o->disp = 4;           // mod 为 10 时跟 4 字节位移
  return 1;
}

static int imm_len(uint8_t a, int opsz16, int rexw) {
  if (a & OPI1) return 1;
  if (a & OPI2) return 2;
  if (a & OPI3) return 3;
  if (a & OPIV) return rexw ? 8 : opsz16 ? 2 : 4;
  if (a & OPIZ) return opsz16 ? 2 : 4;
  return 0;
}

static int hist[17];              // 长度为 k 字节的指令有多少条
static int has[7];                // 带前缀、REX、ModRM、SIB、位移、立即数的指令各有多少条
static int npad;                  // 编译器为对齐循环头填进来的多字节 nop 有多少条
static long total, padbytes;      // 真正的指令与填充各占多少字节
static long decide;               // 为了定出长度，一共必须先读进多少字节
static int nx87, nsse;            // x87 指令与 SSE 指令各有多少条
static long bx87, bsse;           // 它们各占多少字节

// x87 的八个转义操作码是 d8 到 df，当年这些字节把指令交给另一块协处理器芯片去做。
static int is_x87(const Inst *o) { return o->opcode == 1 && o->op1 >= 0xd8 && o->op1 <= 0xdf; }

// SSE 一族一律以 0f 转义，第二个操作码字节落在下面这几段里；标量与打包、单精度与
// 双精度的区别不在操作码上，而在 66、f2、f3 这几个被借作必需前缀的字节上。
static int is_sse(const Inst *o) {
  if (o->opcode < 2 || o->op1 != 0x0f) return 0;
  int b = o->op2;
  return (b >= 0x10 && b <= 0x17) || (b >= 0x28 && b <= 0x2f) ||
         (b >= 0x50 && b <= 0x7f) || b == 0xc2 || (b >= 0xc4 && b <= 0xc6) || b >= 0xd0;
}

// 90 和以 0f 1f 开头的那一族都是什么也不做的指令，编译器拿它们填对齐用的空档。
static int is_nop(const Inst *o) {
  return o->op1 == 0x90 || (o->opcode == 2 && o->op1 == 0x0f && o->op2 == 0x1f);
}

int ilen(const uint8_t *p, int n, Inst *o) {
  static int inited;
  if (!inited) { init(); if (mode32) init32(); inited = 1; }
  memset(o, 0, sizeof *o);
  o->mod = o->reg = o->rm = -1;
  o->why = "";
  int opsz16 = 0;
  while (o->prefix < n && is_prefix(p[o->prefix])) {       // 先把传统前缀数过去
    if (p[o->prefix] == 0x66) opsz16 = 1;
    o->prefix++;
  }
  if (o->prefix >= n) { o->why = "只有前缀，没有操作码"; return 0; }
  int rexw = 0;
  if (!mode32 && (p[o->prefix] & 0xf0) == 0x40) {   // 40 到 4f：REX 前缀，紧挨着操作码
    rexw = (p[o->prefix] >> 3) & 1;       // W 位为 1 时操作数是 64 位
    o->rex = 1;
  }
  int head = o->prefix + o->rex;
  if (head >= n) { o->why = "只有前缀，没有操作码"; return 0; }
  uint8_t a = 0;
  o->opcode = opcode_attr(p + head, n - head, o, &a);
  if (!o->opcode) return 0;
  if (a & OPNO) { o->why = "这个编码不是 64 位模式下的指令"; return 0; }
  int at = head + o->opcode;
  if (a & OPM) {
    if (!addr_len(p + at, n - at, o)) return 0;
    // f6 与 f7 这两个操作码靠 reg 字段分成六条指令，只有 test 那两条带立即数
    if ((o->op1 == 0xf6 || o->op1 == 0xf7) && o->reg >= 2) a &= (uint8_t)~(OPI1 | OPIZ);
  }
  o->imm = imm_len(a, opsz16, rexw);
  o->len = o->prefix + o->rex + o->opcode + o->modrm + o->sib + o->disp + o->imm;
  if (o->len > n) { o->why = "字节不够，立即数或位移读不全"; return 0; }
  if (is_nop(o)) { npad++; padbytes += o->len; return o->len; }
  hist[o->len < 16 ? o->len : 16]++;
  total += o->len;
  // 位移与立即数的长度由前面几段决定，所以定出长度之前必须读进前面这几段
  decide += o->prefix + o->rex + o->opcode + o->modrm + o->sib;
  if (is_x87(o)) { nx87++; bx87 += o->len; }
  else if (is_sse(o)) { nsse++; bsse += o->len; }
  if (o->prefix) has[0]++;
  if (o->rex) has[1]++;
  if (o->opcode > 1) has[2]++;
  if (o->modrm) has[3]++;
  if (o->sib) has[4]++;
  if (o->disp) has[5]++;
  if (o->imm) has[6]++;
  return o->len;
}

void summary(void) {
  int real = ninst - npad;
  printf(" real=%d pad=%d padbytes=%ld avg=%.2f decide=%.2f", real, npad, padbytes,
         real ? (double)total / real : 0.0, real ? (double)decide / real : 0.0);
  for (int k = 1; k <= 16; k++) if (hist[k]) printf(" L%d=%d", k, hist[k]);
  static const char *name[7] = {"pfx", "rex", "esc", "modrm", "sib", "disp", "imm"};
  for (int k = 0; k < 7; k++) printf(" %s=%d", name[k], has[k]);
  printf(" x87=%d x87bytes=%ld sse=%d ssebytes=%ld other=%d",
         nx87, bx87, nsse, bsse, real - nx87 - nsse);
}
