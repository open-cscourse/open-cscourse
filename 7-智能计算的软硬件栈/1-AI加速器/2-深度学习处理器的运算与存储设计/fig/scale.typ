// 第 5 步的测量结果：各种划分方式下的总周期数，括号里是相对一个核的扩展比。
// 数据由 ../code/d5.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let u = 0.00013
  let bx = 3.4
  let rows = (
    ([一个核], 37204, [1.00]),
    ([两个核，按输出通道划分], 29340, [1.27]),
    ([四个核，按输出位置划分], 29708, [1.25]),
    ([四个核，按输出通道划分], 45456, [0.82]),
    ([四个核，片外带宽也加到四倍], 12640, [2.94]),
  )
  for (i, (name, cyc, ratio)) in rows.enumerate() {
    let y = -i * 0.56
    content((bx - 0.15, y + 0.2), anchor: "east", small(name))
    rect((bx, y), (bx + cyc * u, y + 0.4), fill: if i == 4 { accent.lighten(40%) }
      else if i == 3 { warn.lighten(60%) } else { accent.lighten(75%) }, stroke: 0.4pt + ink)
    content((bx + cyc * u + 0.12, y + 0.2), anchor: "west", text(size: 6pt)[#cyc 拍（#ratio 倍）])
  }
  content((0.0, -2.6), anchor: "north-west", small[
    算力加到四倍，时间只缩短四分之一：端口有八成的时间在忙，带宽成了唯一的瓶颈。
    按输出通道划分还要更糟，因为每个核都要把整张输入特征图读一遍。])
})
