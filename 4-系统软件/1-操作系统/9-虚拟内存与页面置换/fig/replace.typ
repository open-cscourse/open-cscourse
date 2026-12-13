// 第 3 步：同一条二十万次访问的引用串上，四种策略的缺页次数随页框数的变化。
// 数据由 ../code/v3.c 的 locality 串测得；时钟与第二次机会逐点相同，所以只画一条。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let frames = (8, 16, 20, 24, 32, 48, 64, 128)
  let opt = (66891, 23907, 19046, 17341, 15095, 12169, 10097, 4899)
  let fifo = (122502, 66589, 51246, 42140, 32504, 24886, 20876, 12296)
  let lru = (120242, 51521, 30533, 22867, 20321, 18829, 17365, 11628)
  let clk = (119184, 47229, 27128, 21866, 20373, 18827, 17383, 11666)
  let H = 5.4
  let top = 125000
  let px(i) = 1.3 + i * 1.33
  let py(v) = 0.6 + v / top * H
  // 坐标轴
  line((1.0, 0.6), (11.4, 0.6), stroke: 0.8pt + ink)
  line((1.0, 0.6), (1.0, 0.6 + H + 0.3), stroke: 0.8pt + ink)
  for v in (0, 25000, 50000, 75000, 100000, 125000) {
    line((0.88, py(v)), (1.0, py(v)), stroke: 0.6pt + ink)
    content((0.78, py(v)), anchor: "east", tiny[#v])
  }
  for (i, f) in frames.enumerate() {
    content((px(i), 0.48), anchor: "north", tiny[#f])
  }
  content((6.2, 0.05), anchor: "north", small[页框数])
  content((0.1, 0.6 + H / 2), anchor: "center", angle: 90deg, small[缺页次数])
  // 四条曲线
  let plot(data, c, dash, label, lx, ly) = {
    for i in range(data.len() - 1) {
      line((px(i), py(data.at(i))), (px(i + 1), py(data.at(i + 1))),
        stroke: (paint: c, thickness: 1.1pt, dash: dash))
    }
    for i in range(data.len()) { circle((px(i), py(data.at(i))), radius: 0.07, fill: c,
      stroke: none) }
    content((lx, ly), anchor: "west", tiny(text(fill: c, label)))
  }
  plot(fifo, warn, "solid", [先进先出], 7.4, 5.3)
  plot(lru, ink, "dashed", [最近最少使用], 7.4, 4.9)
  plot(clk, accent, "solid", [时钟＝第二次机会], 7.4, 4.5)
  plot(opt, good, "solid", [最优], 7.4, 4.1)
})
