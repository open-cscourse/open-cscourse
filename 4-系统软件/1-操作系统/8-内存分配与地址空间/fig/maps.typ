// 第 2 步：本机一个进程的地址空间，各段取自 ../code/m2.c 的一次 maps 输出。
// 地址按实际数值排，但纵向不按比例，否则低端的几页和高端的栈画不到一张图上。
#import "common.typ": *
#show: base
#let rows = (
  ("7ffe72b27000", "rw-p", "132K", "栈，往低地址长", true),
  ("", "", "", "往下 256 个页面是内核留给栈长的空隙，maps 里看不见它", false),
  ("7fb1ac9ff000", "rw-p", "4K", "动态链接器的匿名数据", false),
  ("7fb1ac9c9000", "r-xp", "160K", "动态链接器 ld-linux-x86-64.so.2 的代码", false),
  ("7fb1ac9c6000", "r-xp", "8K", "[vdso]，内核映进来的那几个免陷入的函数", true),
  ("7fb1ac9c2000", "r--p", "16K", "[vvar]，内核写、用户只读的那几页数据", true),
  ("7fb1ac9a5000", "rw-p", "52K", "C 库用 mmap 要来的匿名内存", false),
  ("7fb1ac9a3000", "rw-p", "8K", "libc.so.6 的可写数据", false),
  ("7fb1ac7e6000", "r-xp", "1420K", "libc.so.6 的代码，与别的进程共享同一份物理页", true),
  ("7fb1ac7be000", "r--p", "160K", "libc.so.6 的只读数据", false),
  ("560fb253f000", "rw-p", "132K", "[heap]，malloc 从这里切", true),
  ("560f8d601000", "rw-p", "76K", "C 库启动时要的匿名内存", false),
  ("560f8d600000", "rw-p", "4K", "本程序的可写数据与 bss", true),
  ("560f8d5fe000", "r--p", "8K", "本程序的只读数据，其中一页是重定位之后改回只读的", false),
  ("560f8d5fc000", "r-xp", "8K", "本程序的代码", true),
  ("560f8d5fb000", "r--p", "4K", "本程序的 ELF 头", false),
)
#canvas(length: 1cm, {
  import draw: *
  let n = rows.len()
  for (i, (addr, perm, size, what, hot)) in rows.enumerate() {
    let y = (n - 1 - i) * 0.46
    if perm == "" {
      line((0, y + 0.06), (9.6, y + 0.06),
        stroke: (paint: luma(150), thickness: 0.6pt, dash: "dashed"))
      content((0.1, y + 0.12), anchor: "south-west", tiny(text(fill: luma(110))[#what]))
    } else {
      unit(draw, (0, y), (1.9, y + 0.38), tiny[#addr], new: hot)
      unit(draw, (1.9, y), (2.9, y + 0.38), tiny[#perm], new: hot)
      unit(draw, (2.9, y), (3.8, y + 0.38), tiny[#size], new: hot)
      content((3.95, y + 0.19), anchor: "west", tiny[#what])
    }
  }
  content((0, -0.35), anchor: "north-west", small[一共 24 段，合计 2636 KiB，权限末位的 p 表示私有。])
  line((-0.25, 0), (-0.25, (n - 1) * 0.46 + 0.38), stroke: 0.8pt + ink, mark: both(ink))
  content((-0.4, (n - 1) * 0.46 / 2), angle: 90deg, anchor: "south", small[地址从低到高])
})
