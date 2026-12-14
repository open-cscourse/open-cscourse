// 第 5 步：基数排序的一趟里有两处前缀和。结构依据飞智开源课程
// 《Reduce、Scan 和 Sort 算子的 Triton 实现》，图中不含任何实测数字。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let w = 0.52
  let key = (2, 0, 1, 2, 0, 0, 1, 2)
  let intra = (0, 0, 0, 1, 1, 2, 1, 2)
  let hist = (3, 2, 3)
  let off = (0, 3, 5)
  let pos = ()
  for i in range(8) { pos.push(off.at(key.at(i)) + intra.at(i)) }
  let row(y, lab, vals, c) = {
    content((1.9, y + 0.19), anchor: "east", tiny(lab))
    for i in range(8) {
      rect((2.0 + i * w, y), (2.0 + i * w + w, y + 0.38), stroke: 0.6pt + ink, fill: c)
      content((2.0 + i * w + w / 2, y + 0.19), tiny(vals.at(i)))
    }
  }
  row(3.5, [取出的键（某两位）], key.map(v => [#v]), grey)
  row(2.8, [同键在它前面的个数], intra.map(v => [#v]), accent.lighten(90%))
  row(2.1, [目标位置], pos.map(v => [#v]), accent.lighten(72%))
  row(1.4, [散布之后], (0, 0, 0, 1, 1, 2, 2, 2).map(v => [#v]), luma(246))
  for i in range(8) {
    line((2.0 + i * w + w / 2, 2.1), (2.0 + pos.at(i) * w + w / 2, 1.78),
      stroke: 0.5pt + accent, mark: arrow(accent))
  }
  // 右侧：全局直方图与它的排除式前缀和
  let bx = 6.9
  content((bx + 1.4, 4.28), anchor: "south", small[全局直方图与它的排除式前缀和])
  for k in range(3) {
    rect((bx + k * 0.95, 3.5), (bx + k * 0.95 + 0.8, 3.88), stroke: 0.6pt + ink, fill: grey)
    content((bx + k * 0.95 + 0.4, 3.69), tiny[键 #k: #hist.at(k)])
    line((bx + k * 0.95 + 0.4, 3.5), (bx + k * 0.95 + 0.4, 3.18),
      stroke: 0.5pt + accent, mark: arrow(accent))
    rect((bx + k * 0.95, 2.8), (bx + k * 0.95 + 0.8, 3.18), stroke: 0.7pt + accent,
      fill: accent.lighten(85%))
    content((bx + k * 0.95 + 0.4, 2.99), tiny[起点 #off.at(k)])
  }
  content((bx - 0.05, 2.62), anchor: "north-west", box(width: 5.9cm, tiny[
    一个元素的目标位置由两部分相加而成：键比它小的元素总数，
    这是全局直方图上的一次排除式前缀和；加上前面与它同键的元素个数，
    这是同键掩码上的一次排除式前缀和。]))
  content((0, 1.1), anchor: "north-west", box(width: 13.4cm, small[
    取若干位作为键做一次计数排序，两处位置都由前缀和算出。
    位值制保证高位权重大于低位，而计数排序是稳定的，所以从低位往高位逐趟扫描就排好了整个数值。
    英伟达的 OneSweep 把每趟的数据搬运降到约 $2n$，办法是各趟共用一份与数组顺序无关的全局直方图。]))
})
