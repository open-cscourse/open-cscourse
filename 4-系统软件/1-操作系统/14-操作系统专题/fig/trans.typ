// 地址翻译的压力从哪里来，以及三条出路各把哪一项换掉。
// 红色是代价，蓝色是出路。实测数字取自 4.1.9 与 ISCA 2013 那篇论文。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 上半：一次翻译要走的路
  content((0, 3.9), anchor: "west", small(strong[压力从哪里来]))
  for i in range(4) {
    unit(draw, (i * 1.5, 3.0), (i * 1.5 + 1.3, 3.6), tiny[第 #(i + 1) 级表])
    if i < 3 { line((i * 1.5 + 1.3, 3.3), (i * 1.5 + 1.5, 3.3), stroke: 0.8pt + ink, mark: arrow(ink)) }
  }
  content((6.2, 3.3), anchor: "west", tiny[翻译缓存没命中就要这样走一遍，每级一次访存])
  unit(draw, (0, 2.0), (5.8, 2.7), align(center, tiny[
    翻译缓存的表项数是定死的，一项管 4 KiB，\
    内存涨到几十 GiB 之后它能覆盖的那一小片就不够用了]), col: warn, bg: warn.lighten(93%))
  content((6.0, 2.35), anchor: "west", box(width: 7.0cm, tiny[
    #text(fill: warn)[一个 96 GiB 机器上的图算例：4 KiB 页时 51% 的周期花在翻译缺失上，
    换 2 MiB 大页仍有 10%。]]))
  // 下半：三条出路
  content((0, 1.55), anchor: "west", small(strong[三条出路，各换掉一项]))
  let ways = (
    ("把页做大", "一项管 2 MiB 而不是 4 KiB，遍历还少走一级",
     "4.1.9 实测随机访问从 80 纳秒降到 42 纳秒；代价是粒度一粗，\n访问位、脏位与按页记账就都变钝了"),
    ("换页表的结构", "基数树改成散列表，深度不再随地址空间增长",
     "代价是失去了“一张表项管一片连续地址”的局部性，\n而且冲突链本身要再访存"),
    ("把翻译搬出去", "一段连续的虚拟地址用基址、界限、偏移三个寄存器直接映射，根本不进页表",
     "代价是这一段上按页做的事全部放弃；\n服务器上的大块数据正好不需要那些本事"),
  )
  for (i, w) in ways.enumerate() {
    let y = 1.1 - i * 1.05
    unit(draw, (0, y - 0.85), (1.9, y), small(w.at(0)), new: true)
    content((2.1, y - 0.42), anchor: "west", box(width: 4.6cm, tiny(w.at(1))))
    content((7.0, y - 0.42), anchor: "west", box(width: 6.2cm, tiny(text(fill: ink.lighten(15%), w.at(2)))))
  }
})
