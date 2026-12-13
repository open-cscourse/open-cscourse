// 第 1 步的代价：写时复制。fork 只复制页表，被写的那一页才真的复制。
// 三个数字由 ../code/p1.c 的 cow 模式在本机测得。
#import "common.typ": *
#show: base
#let pagetable(draw, x, y, title, c) = {
  import draw: *
  rect((x, y), (x + 1.5, y + 1.9), radius: 0.08, stroke: 0.9pt + c, fill: c.lighten(94%))
  content((x + 0.75, y + 1.72), small(text(fill: c, title)))
  for k in range(4) {
    let yy = y + 1.25 - k * 0.35
    rect((x + 0.12, yy), (x + 1.38, yy + 0.3), radius: 0.03, stroke: 0.5pt + ink, fill: white)
  }
}
#canvas(length: 1cm, {
  import draw: *
  // 左：刚 fork 完
  content((2.6, 4.6), small[刚 `fork` 完])
  pagetable(draw, 0, 2.3, [父 页表], ink)
  pagetable(draw, 0, 0.0, [子 页表], accent)
  for k in range(4) {
    let yy = 4.0 - k * 0.5
    rect((3.6, yy - 0.2), (5.2, yy + 0.2), radius: 0.04, stroke: 0.6pt + ink, fill: grey)
    content((4.4, yy), small[物理页 #(k + 1)])
    line((1.5, 3.7 - k * 0.35), (3.6, yy), stroke: 0.5pt + ink)
    line((1.5, 1.4 - k * 0.35), (3.6, yy), stroke: 0.5pt + accent)
  }
  content((4.4, 1.75), anchor: "north", small(text(fill: warn)[两边的页表项都被标成只读]))

  // 右：子进程写了第 2 页之后
  content((9.2, 4.6), small[子进程写了一页之后])
  pagetable(draw, 6.6, 2.3, [父 页表], ink)
  pagetable(draw, 6.6, 0.0, [子 页表], accent)
  for k in range(4) {
    let yy = 4.0 - k * 0.5
    rect((10.2, yy - 0.2), (11.8, yy + 0.2), radius: 0.04, stroke: 0.6pt + ink, fill: grey)
    content((11.0, yy), small[物理页 #(k + 1)])
    line((8.1, 3.7 - k * 0.35), (10.2, yy), stroke: 0.5pt + ink)
    if k != 1 { line((8.1, 1.4 - k * 0.35), (10.2, yy), stroke: 0.5pt + accent) }
  }
  rect((10.2, 1.3), (11.8, 1.7), radius: 0.04, stroke: 0.8pt + accent, fill: accent.lighten(80%))
  content((11.0, 1.5), small(text(fill: accent)[新的一页]))
  line((8.1, 1.05), (10.2, 1.5), stroke: 0.8pt + accent, mark: arrow(accent))
  content((11.9, 3.4), anchor: "west", box(width: 2.4cm, small(text(fill: accent)[
    写它时硬件报一次缺页，内核复制这一页并把两边各自改回可写])))

  // 实测
  content((0, -0.7), anchor: "west", small[
    占 1 MiB 的进程 `fork` 一次 0.13 毫秒，占 512 MiB 的 0.72 毫秒：内存差五百倍而耗时差五倍。])
  content((0, -1.15), anchor: "west", small[
    把这 512 MiB 排除在透明大页之外，页表项从 256 个变成 131072 个，`fork` 涨到 14.6 毫秒。])
  content((0, -1.6), anchor: "west", small[
    子进程逐页各写一字节，自己的脏页涨到 524332 KiB，次缺页正好 131072 次。])
})
