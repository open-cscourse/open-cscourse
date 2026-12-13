// 第 4 步：x86-64 四级页表下的地址空间划分。用户那一半的上界由 ../code/m4.c 二分测得，
// 内核那一半的各区按 Linux 6.12 的 Documentation/arch/x86/x86_64/mm.rst。
#import "common.typ": *
#show: base
#let rows = (
  ("0000000000000000", "0000 7fff ffff ffff", "128 TiB", "用户空间，每个进程各一套", true),
  ("0000800000000000", "ffff 7fff ffff ffff", "约 16M TiB", "非正规地址，硬件直接拒绝", false),
  ("ffff888000000000", "ffff c87f ffff ffff", "64 TiB", "全部物理内存的直接映射", true),
  ("ffffc90000000000", "ffff e8ff ffff ffff", "32 TiB", "vmalloc 与 ioremap，物理上不必连续", true),
  ("ffffea0000000000", "ffff eaff ffff ffff", "1 TiB", "vmemmap，每个物理页一项", false),
  ("ffffffff80000000", "ffff ffff bfff ffff", "1 GiB", "内核代码，本机 _text 在往上 940 MiB 处", true),
)
#canvas(length: 1cm, {
  import draw: *
  let n = rows.len()
  for (i, (lo, hi, size, what, hot)) in rows.enumerate() {
    let y = (n - 1 - i) * 0.5
    unit(draw, (0, y), (2.6, y + 0.42), tiny[#lo], new: hot)
    unit(draw, (2.6, y), (5.4, y + 0.42), tiny[#hi], new: hot)
    unit(draw, (5.4, y), (6.6, y + 0.42), tiny[#size], new: hot)
    content((6.75, y + 0.21), anchor: "west", tiny[#what])
  }
  line((-0.55, (n - 1) * 0.5), (-0.55, (n - 1) * 0.5 + 0.42), stroke: 1pt + accent, mark: both(accent))
  content((-0.7, (n - 1) * 0.5 + 0.21), angle: 90deg, anchor: "south", tiny[用户])
  content((-0.7, (n - 2) * 0.5 + 0.21), angle: 90deg, anchor: "south", tiny(text(fill: luma(120))[空洞]))
  line((-0.55, 0), (-0.55, (n - 3) * 0.5 + 0.42), stroke: 1pt + warn, mark: both(warn))
  content((-0.7, ((n - 3) * 0.5 + 0.42) / 2), angle: 90deg, anchor: "south", tiny[内核])
  content((0, -0.3), anchor: "north-west", small[本机实测的用户上界正是 0x7ffffffff000，合 128 TiB。])
})
