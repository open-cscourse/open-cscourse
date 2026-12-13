/* 一个只够用的静态链接器：读入若干 x86-64 的可重定位文件，合并同名的节，
   给每个符号定下最终地址，按 psABI 的公式填回引用处，写出一个可执行文件。
   用法：mylink -o <输出> <输入.o>...   加 -v 打印每一条重定位的算式。 */
#include <elf.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define BASE 0x400000                  /* 可执行文件被装进内存的基地址 */
#define PAGE 0x1000

enum { OUT_TEXT, OUT_RODATA, OUT_DATA, OUT_BSS, NOUT };
static const char *out_name[NOUT] = { ".text", ".rodata", ".data", ".bss" };
static unsigned long out_addr[NOUT], out_size[NOUT];

typedef struct {                       /* 一个输入文件 */
  const char *path;
  unsigned char *buf;
  Elf64_Ehdr *eh;
  Elf64_Shdr *sh;
  const char *shstr;
  unsigned long *place;                /* 第 i 个节在输出里的地址，0 表示不装载 */
  int *bucket;                         /* 第 i 个节落到哪个输出节 */
} Obj;

typedef struct { const char *name; unsigned long addr; int weak, defined; } Sym;

static Obj obj[8];
static int nobj;
static Sym gsym[256];
static int ngsym, verbose;

static void die(const char *fmt, const char *a) {
  fprintf(stderr, "mylink: ");
  fprintf(stderr, fmt, a);
  fprintf(stderr, "\n");
  exit(1);
}

static void load(const char *path) {               /* 把一个 .o 整个读进内存 */
  FILE *f = fopen(path, "rb");
  if (!f) die("打不开 %s", path);
  fseek(f, 0, SEEK_END);
  long n = ftell(f);
  rewind(f);
  Obj *o = &obj[nobj++];
  o->path = path;
  o->buf = malloc((size_t)n);
  if (fread(o->buf, 1, (size_t)n, f) != (size_t)n) die("读不完 %s", path);
  fclose(f);
  o->eh = (Elf64_Ehdr *)o->buf;
  if (memcmp(o->eh->e_ident, ELFMAG, SELFMAG) != 0) die("%s 不是 ELF 文件", path);
  if (o->eh->e_type != ET_REL) die("%s 不是可重定位文件", path);
  if (o->eh->e_machine != EM_X86_64) die("%s 不是 x86-64 的目标文件", path);
  o->sh = (Elf64_Shdr *)(o->buf + o->eh->e_shoff);
  o->shstr = (char *)(o->buf + o->sh[o->eh->e_shstrndx].sh_offset);
  o->place = calloc(o->eh->e_shnum, sizeof(unsigned long));
  o->bucket = calloc(o->eh->e_shnum, sizeof(int));
}

/* 第一遍：按四个输出节分别给每个输入节定地址，同时记下节的归属。 */
static void layout(void) {
  unsigned long cur = BASE + PAGE;
  for (int b = 0; b < NOUT; b++) {
    if (b == OUT_DATA) cur = (cur + PAGE - 1) & ~(unsigned long)(PAGE - 1);
    out_addr[b] = cur;
    for (int i = 0; i < nobj; i++)
      for (unsigned j = 1; j < obj[i].eh->e_shnum; j++) {
        Elf64_Shdr *s = &obj[i].sh[j];
        const char *nm = obj[i].shstr + s->sh_name;
        if (!(s->sh_flags & SHF_ALLOC)) continue;
        if (strncmp(nm, out_name[b], strlen(out_name[b])) != 0) continue;
        if (b == OUT_DATA && strncmp(nm, ".data", 5) != 0) continue;
        unsigned long a = s->sh_addralign ? s->sh_addralign : 1;
        cur = (cur + a - 1) & ~(a - 1);
        obj[i].place[j] = cur;
        obj[i].bucket[j] = b;
        cur += s->sh_size;
      }
    out_size[b] = cur - out_addr[b];
  }
}

/* 第二遍：扫描各文件的符号表，把全局符号的定义收进一张表，按强弱决定取谁。 */
static void collect(void) {
  for (int i = 0; i < nobj; i++)
    for (unsigned j = 1; j < obj[i].eh->e_shnum; j++) {
      if (obj[i].sh[j].sh_type != SHT_SYMTAB) continue;
      Elf64_Sym *st = (Elf64_Sym *)(obj[i].buf + obj[i].sh[j].sh_offset);
      const char *str = (char *)(obj[i].buf + obj[i].sh[obj[i].sh[j].sh_link].sh_offset);
      unsigned n = obj[i].sh[j].sh_size / sizeof(Elf64_Sym);
      for (unsigned k = 1; k < n; k++) {
        int bind = ELF64_ST_BIND(st[k].st_info);
        if (bind != STB_GLOBAL && bind != STB_WEAK) continue;
        const char *nm = str + st[k].st_name;
        int defined = st[k].st_shndx != SHN_UNDEF && st[k].st_shndx < SHN_LORESERVE;
        Sym *e = NULL;
        for (int t = 0; t < ngsym; t++)
          if (strcmp(gsym[t].name, nm) == 0) e = &gsym[t];
        if (!e) { e = &gsym[ngsym++]; e->name = nm; e->addr = 0; e->defined = 0; e->weak = 1; }
        if (!defined) continue;
        if (e->defined && !e->weak && bind != STB_WEAK) die("符号 %s 重复定义", nm);
        if (e->defined && !e->weak) continue;          /* 已经有强定义，弱的让路 */
        e->addr = obj[i].place[st[k].st_shndx] + st[k].st_value;
        e->defined = 1;
        e->weak = bind == STB_WEAK;
      }
    }
  for (int t = 0; t < ngsym; t++)
    if (!gsym[t].defined) die("找不到符号 %s 的定义", gsym[t].name);
}

static unsigned long symval(Obj *o, Elf64_Sym *st, const char *str, unsigned k) {
  if (ELF64_ST_BIND(st[k].st_info) == STB_LOCAL) {     /* 局部符号就在本文件里 */
    if (st[k].st_shndx >= SHN_LORESERVE) return st[k].st_value;
    return o->place[st[k].st_shndx] + st[k].st_value;
  }
  for (int t = 0; t < ngsym; t++)
    if (strcmp(gsym[t].name, str + st[k].st_name) == 0) return gsym[t].addr;
  die("符号 %s 没有解析", str + st[k].st_name);
  return 0;
}

/* 第三遍：逐条重定位。S 是符号地址，A 是加数，P 是被改写的那几个字节的地址。 */
static void relocate(unsigned char *image) {
  for (int i = 0; i < nobj; i++)
    for (unsigned j = 1; j < obj[i].eh->e_shnum; j++) {
      Elf64_Shdr *rs = &obj[i].sh[j];
      if (rs->sh_type != SHT_RELA || !obj[i].place[rs->sh_info]) continue;
      Elf64_Rela *r = (Elf64_Rela *)(obj[i].buf + rs->sh_offset);
      Elf64_Sym *st = (Elf64_Sym *)(obj[i].buf + obj[i].sh[rs->sh_link].sh_offset);
      const char *str = (char *)(obj[i].buf + obj[i].sh[obj[i].sh[rs->sh_link].sh_link].sh_offset);
      for (unsigned k = 0; k < rs->sh_size / sizeof(Elf64_Rela); k++) {
        unsigned long P = obj[i].place[rs->sh_info] + r[k].r_offset;
        unsigned type = ELF64_R_TYPE(r[k].r_info);
        unsigned long idx = ELF64_R_SYM(r[k].r_info);
        unsigned long S = symval(&obj[i], st, str, (unsigned)idx);
        long A = r[k].r_addend, val;
        unsigned char *at = image + (P - BASE);
        const char *how;
        switch (type) {
        case R_X86_64_64:    val = (long)S + A;              how = "S + A";     break;
        case R_X86_64_32:
        case R_X86_64_32S:   val = (long)S + A;              how = "S + A";     break;
        case R_X86_64_PC32:
        case R_X86_64_PLT32: val = (long)S + A - (long)P;    how = "S + A - P"; break;
        default: die("还不支持的重定位类型 %u", (char *)(long)type); return;
        }
        if (type == R_X86_64_64) memcpy(at, &val, 8);
        else { int w = (int)val; memcpy(at, &w, 4); }
        if (verbose)
          printf("%-9s %-14s S=%#lx A=%ld P=%#lx %s = %#x\n",
                 str + st[idx].st_name, type == R_X86_64_64 ? "R_X86_64_64" :
                 type == R_X86_64_PC32 ? "R_X86_64_PC32" :
                 type == R_X86_64_PLT32 ? "R_X86_64_PLT32" : "R_X86_64_32",
                 S, A, P, how, (unsigned)val);
      }
    }
}

int main(int argc, char **argv) {
  const char *out = "a.out";
  for (int i = 1; i < argc; i++) {
    if (strcmp(argv[i], "-o") == 0 && i + 1 < argc) out = argv[++i];
    else if (strcmp(argv[i], "-v") == 0) verbose = 1;
    else load(argv[i]);
  }
  if (!nobj) die("没有输入文件%s", "");
  layout();
  collect();

  unsigned long lo = out_addr[OUT_TEXT], hi = out_addr[OUT_BSS] + out_size[OUT_BSS];
  unsigned char *image = calloc(1, hi - BASE);
  for (int i = 0; i < nobj; i++)                       /* 把各节的字节搬到映像里 */
    for (unsigned j = 1; j < obj[i].eh->e_shnum; j++)
      if (obj[i].place[j] && obj[i].sh[j].sh_type == SHT_PROGBITS)
        memcpy(image + (obj[i].place[j] - BASE),
               obj[i].buf + obj[i].sh[j].sh_offset, obj[i].sh[j].sh_size);
  relocate(image);

  unsigned long entry = 0;                             /* 入口就是 _start 的地址 */
  for (int t = 0; t < ngsym; t++)
    if (strcmp(gsym[t].name, "_start") == 0) entry = gsym[t].addr;
  if (!entry) die("没有 _start%s", "");

  /* 两个可装载段：代码与只读数据一段，可写数据与 bss 一段。p_vaddr 与 p_offset
     必须模页大小同余，所以这里直接让段在文件里的偏移等于它的地址减去基地址。 */
  unsigned long rx_off = lo - BASE, rx_len = out_addr[OUT_DATA] - lo;
  unsigned long rw_off = out_addr[OUT_DATA] - BASE;
  unsigned long rw_file = out_size[OUT_DATA], rw_mem = hi - out_addr[OUT_DATA];
  Elf64_Ehdr eh = { .e_ident = { 0x7f, 'E', 'L', 'F', ELFCLASS64, ELFDATA2LSB, EV_CURRENT },
    .e_type = ET_EXEC, .e_machine = EM_X86_64, .e_version = EV_CURRENT, .e_entry = entry,
    .e_phoff = sizeof(Elf64_Ehdr), .e_ehsize = sizeof(Elf64_Ehdr),
    .e_phentsize = sizeof(Elf64_Phdr), .e_phnum = 2 };
  Elf64_Phdr ph[2] = {
    { PT_LOAD, PF_R | PF_X, rx_off, lo, lo, rx_len, rx_len, PAGE },
    { PT_LOAD, PF_R | PF_W, rw_off, out_addr[OUT_DATA], out_addr[OUT_DATA],
      rw_file, rw_mem, PAGE } };
  /* 节头表对运行毫无用处，内核只看程序头表；但没有它 objdump 就什么也看不到，
     所以还是把四个输出节登记一遍。 */
  char shstr[64] = "";
  unsigned long slen = 1;
  Elf64_Shdr sec[NOUT + 2];
  memset(sec, 0, sizeof sec);
  int nsec = 1;
  for (int b = 0; b < NOUT; b++) {
    if (!out_size[b]) continue;
    strcpy(shstr + slen, out_name[b]);
    sec[nsec] = (Elf64_Shdr){ .sh_name = (Elf64_Word)slen,
      .sh_type = b == OUT_BSS ? SHT_NOBITS : SHT_PROGBITS,
      .sh_flags = SHF_ALLOC | (b == OUT_TEXT ? SHF_EXECINSTR : 0)
                | (b >= OUT_DATA ? SHF_WRITE : 0),
      .sh_addr = out_addr[b], .sh_offset = out_addr[b] - BASE,
      .sh_size = out_size[b], .sh_addralign = 8 };
    slen += strlen(out_name[b]) + 1;
    nsec++;
  }
  strcpy(shstr + slen, ".shstrtab");
  unsigned long shstr_off = rw_off + rw_file, shstr_name = slen;
  slen += strlen(".shstrtab") + 1;
  sec[nsec++] = (Elf64_Shdr){ .sh_name = (Elf64_Word)shstr_name, .sh_type = SHT_STRTAB,
    .sh_offset = shstr_off, .sh_size = slen, .sh_addralign = 1 };
  eh.e_shoff = shstr_off + slen;
  eh.e_shentsize = sizeof(Elf64_Shdr);
  eh.e_shnum = (Elf64_Half)nsec;
  eh.e_shstrndx = (Elf64_Half)(nsec - 1);

  FILE *f = fopen(out, "wb");
  if (!f) die("写不了 %s", out);
  fwrite(&eh, sizeof eh, 1, f);
  fwrite(ph, sizeof ph, 1, f);
  fseek(f, (long)rx_off, SEEK_SET);
  fwrite(image + rx_off, 1, rx_len + rw_file, f);
  fwrite(shstr, 1, slen, f);
  fwrite(sec, sizeof(Elf64_Shdr), (size_t)nsec, f);
  fclose(f);
  printf("入口 %#lx  .text %#lx+%#lx  .rodata %#lx+%#lx  .data %#lx+%#lx  .bss %#lx+%#lx\n",
         entry, out_addr[OUT_TEXT], out_size[OUT_TEXT], out_addr[OUT_RODATA],
         out_size[OUT_RODATA], out_addr[OUT_DATA], out_size[OUT_DATA],
         out_addr[OUT_BSS], out_size[OUT_BSS]);
  return 0;
}
