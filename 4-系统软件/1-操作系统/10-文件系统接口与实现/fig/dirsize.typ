// 第 6 步：查一个名字的代价随目录条目数怎样变。横轴与纵轴都是相对于最小那一档的倍数。
// 灰色是镜像里定长目录项加线性扫描实测的块读次数，蓝色是本机 ext4 上实测的查找耗时。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let x0 = 0.0
  let y0 = 0.0
  let sx = 0.42        // 横轴：条目数是最小那一档的多少倍
  let sy = 0.19        // 纵轴：查找代价是最小那一档的多少倍
  line((x0, y0), (x0 + 9.2, y0), stroke: 0.8pt + ink, mark: arrow(ink))
  line((x0, y0), (x0, y0 + 4.8), stroke: 0.8pt + ink, mark: arrow(ink))
  content((x0 + 9.2, y0 + 0.12), anchor: "south-east", tiny[条目数的倍数])
  content((x0 - 0.1, y0 + 4.8), anchor: "north-east", tiny[查找代价的倍数])
  for v in (1, 5, 10, 15, 20) {
    line((x0 + v * sx, y0), (x0 + v * sx, y0 - 0.12), stroke: 0.5pt + ink)
    content((x0 + v * sx, y0 - 0.16), anchor: "north", tiny[#v])
  }
  for v in (1, 5, 10, 15, 20) {
    line((x0, y0 + v * sy), (x0 - 0.12, y0 + v * sy), stroke: 0.5pt + ink)
    content((x0 - 0.16, y0 + v * sy), anchor: "east", tiny[#v])
  }
  // 镜像里的线性扫描：100、500、2000 个条目各读 17、92、374 个块
  let lin = ((1.0, 1.0), (5.0, 5.41), (20.0, 22.0))
  for i in range(lin.len() - 1) {
    line((x0 + lin.at(i).at(0) * sx, y0 + lin.at(i).at(1) * sy),
      (x0 + lin.at(i + 1).at(0) * sx, y0 + lin.at(i + 1).at(1) * sy), stroke: 1pt + ink)
  }
  for p in lin { circle((x0 + p.at(0) * sx, y0 + p.at(1) * sy), radius: 0.07, fill: ink,
    stroke: none) }
  content((x0 + 20 * sx + 0.15, y0 + 22 * sy), anchor: "west", tiny[定长目录项\ 加线性扫描])
  // 本机 ext4：1000、4000、16000 个条目的查找耗时几乎不变
  let ht = ((1.0, 1.0), (4.0, 1.01), (16.0, 0.99))
  for i in range(ht.len() - 1) {
    line((x0 + ht.at(i).at(0) * sx, y0 + ht.at(i).at(1) * sy),
      (x0 + ht.at(i + 1).at(0) * sx, y0 + ht.at(i + 1).at(1) * sy), stroke: 1pt + accent)
  }
  for p in ht { circle((x0 + p.at(0) * sx, y0 + p.at(1) * sy), radius: 0.07, fill: accent,
    stroke: none) }
  content((x0 + 16 * sx + 0.15, y0 + 1.0 * sy + 0.1), anchor: "west",
    tiny(text(fill: accent)[本机 ext4 的目录]))
})
