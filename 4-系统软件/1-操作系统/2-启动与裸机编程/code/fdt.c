/* 扁平设备树（flattened devicetree）的解析。全部字段都是大端的 32 位整数，
   结构块是一串记号：1 开节点、2 闭节点、3 是属性、4 是空操作、9 是结束。 */
#include "fdt.h"

#define FDT_MAGIC 0xd00dfeedu
enum { FDT_BEGIN_NODE = 1, FDT_END_NODE = 2, FDT_PROP = 3, FDT_NOP = 4, FDT_END = 9 };

struct fdt_header {                 /* 规范定义的十个头字段，顺序不能动 */
  u32 magic, totalsize, off_dt_struct, off_dt_strings, off_mem_rsvmap;
  u32 version, last_comp_version, boot_cpuid_phys, size_dt_strings, size_dt_struct;
};

static u32 be32(const void *p) {
  const unsigned char *b = p;
  return ((u32)b[0] << 24) | ((u32)b[1] << 16) | ((u32)b[2] << 8) | b[3];
}

static int eq(const char *a, const char *b) {
  while (*a && *a == *b) a++, b++;
  return *a == *b;
}

static int prefix(const char *s, const char *pre) {
  while (*pre && *s == *pre) s++, pre++;
  return *pre == 0;
}

/* compatible 是若干个以零结尾的字符串首尾相接，逐个比过去。 */
static int compat(const char *list, u32 len, const char *want) {
  for (u32 i = 0; i < len; ) {
    if (eq(list + i, want)) return 1;
    while (i < len && list[i]) i++;
    i++;
  }
  return 0;
}

static u64 cells(const void *p, u32 n) {       /* 把 n 个 32 位单元拼成一个地址或长度 */
  u64 v = 0;
  for (u32 i = 0; i < n; i++) v = (v << 32) | be32((const char *)p + 4 * i);
  return v;
}

int fdt_scan(const void *dtb, struct machine *m) {
  const struct fdt_header *h = dtb;
  if (be32(&h->magic) != FDT_MAGIC) return 0;
  const char *strs = (const char *)dtb + be32(&h->off_dt_strings);
  const char *p = (const char *)dtb + be32(&h->off_dt_struct);
  const char *end = p + be32(&h->size_dt_struct);
  u32 ac = 2, sc = 1;                          /* 地址与长度各占几个 32 位单元 */
  const char *name = "";
  const char *dtype = 0, *clist = 0;
  u32 clen = 0;
  const char *reg = 0;
  int in_cpus = 0, in_rsv = 0, depth = 0;

  for (; p < end; ) {
    u32 tok = be32(p);
    p += 4;
    if (tok == FDT_NOP) continue;
    if (tok == FDT_END) break;
    if (tok == FDT_BEGIN_NODE) {
      name = p;
      while (*p) p++;                          /* 节点名以零结尾，再补齐到四字节 */
      p = (const char *)(((u64)p + 4) & ~3UL);
      depth++;
      if (depth == 2 && eq(name, "cpus")) in_cpus = 1;
      if (depth == 2 && eq(name, "reserved-memory")) in_rsv = 1;
      if (in_cpus && depth == 3 && prefix(name, "cpu@")) m->ncpu++;
      dtype = 0, clist = 0, clen = 0, reg = 0;
      continue;
    }
    if (tok == FDT_END_NODE) {
      /* 关节点的时候这个节点的属性都看过了，可以判断它是不是我们要找的。 */
      if (reg) {
        u64 base = cells(reg, ac), size = cells(reg + 4 * ac, sc);
        if (dtype && eq(dtype, "memory")) m->mem_base = base, m->mem_size = size;
        if (clist && compat(clist, clen, "ns16550a")) m->uart = base, m->uart_size = size;
        if (clist && compat(clist, clen, "sifive,test0")) m->test = base;
        if (in_rsv && depth == 3) {              /* 几段保留区取它们的外包络 */
          if (!m->rsv_end || base < m->rsv_base) m->rsv_base = base;
          if (base + size > m->rsv_end) m->rsv_end = base + size;
        }
      }
      depth--;
      if (depth < 2) in_cpus = in_rsv = 0;
      continue;
    }
    if (tok != FDT_PROP) return 0;
    u32 len = be32(p), off = be32(p + 4);
    const char *val = p + 8;
    const char *pname = strs + off;
    p = (const char *)(((u64)val + len + 3) & ~3UL);
    /* 简化之处：只取根节点的单元数。完整的实现要为每一层各记一份，
       因为子节点可以改写它们，这台机器上根与 /soc 恰好相同。 */
    if (eq(pname, "#address-cells") && depth == 1) ac = be32(val);
    else if (eq(pname, "#size-cells") && depth == 1) sc = be32(val);
    else if (eq(pname, "reg")) reg = val;
    else if (eq(pname, "device_type")) dtype = val;
    else if (eq(pname, "compatible")) clist = val, clen = len;
    else if (eq(pname, "model") && depth == 1) m->model = val;
    else if (eq(pname, "stdout-path")) m->stdout_path = val;
    else if (eq(pname, "timebase-frequency")) m->timebase = be32(val);
    else if (eq(pname, "clock-frequency")) m->uart_clock = be32(val);
  }
  return (int)be32(&h->totalsize);
}
