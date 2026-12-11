// 第 3 步：整个层的 21 条指令在三个部件上的时序。每一段的起止拍由 ../code/t3.c 的
// schedule() 在编译期算出，execute() 真正跑一遍得到的是同样的 29436 拍。
#import "common.typ": *
#show: base
#let u = 10.0 / 29436
#let x0 = 1.5
#canvas(length: 1cm, {
  import draw: *
  let bar(y, a, b, col, label) = {
    rect((x0 + a * u, y), (x0 + b * u, y + 0.42), fill: col, stroke: 0.35pt + ink)
    if label != none { content((x0 + (a + b) / 2 * u, y + 0.21), text(size: 5.5pt, label)) }
  }
  content((x0 - 0.15, 2.21), anchor: "east", small[片外端口])
  content((x0 - 0.15, 1.41), anchor: "east", small[矩阵乘单元])
  content((x0 - 0.15, 0.61), anchor: "east", small[激活流水线])
  bar(2.0, 0, 4800, accent.lighten(70%), [读主机内存])
  for (a, b) in ((4800, 4885), (4885, 4970), (4970, 5055), (5055, 5140), (7063, 7148),
    (9141, 9226), (11219, 11304), (13297, 13382), (15375, 15460)) {
    bar(2.0, a, b, warn.lighten(55%), none)
  }
  bar(2.0, 25255, 29436, accent.lighten(70%), [写主机内存])
  for j in range(9) { bar(1.2, 4985 + j * 2078, 4985 + (j + 1) * 2078, accent.lighten(85%), none) }
  content((x0 + (4985 + 9 * 2078 / 2) * u, 1.68), anchor: "south",
    text(size: 5.5pt)[九条矩阵乘指令，各 2078 拍])
  bar(0.4, 23687, 25255, luma(215), [激活])
  line((x0, 0.15), (x0 + 29436 * u, 0.15), stroke: 0.8pt + ink, mark: arrow(ink))
  for c in (0, 10000, 20000, 29436) {
    line((x0 + c * u, 0.15), (x0 + c * u, 0.03), stroke: 0.7pt + ink)
    content((x0 + c * u, -0.05), anchor: "north", text(size: 6pt)[#c])
  }
  content((x0 + 5000 * u, 2.65), anchor: "south", text(size: 6pt, fill: warn)[
    九条读权重指令，各 85 拍，前四条趁第一次装入时就发了出去])
  line((x0 + 5000 * u, 2.6), (x0 + 5000 * u, 2.45), stroke: 0.5pt + warn)
  content((x0 - 1.5, -0.5), anchor: "north-west", small[
    五种指令一共 21 条，没有一条用于算地址或判断循环。])
})
