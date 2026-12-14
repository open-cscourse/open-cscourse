// 第 2 步：加速比与效率随线程数的变化，数字由 ../code/p2.c 测得（free 模式，多轮取最快）。
// 蓝线是加速比，刻度在左；虚线是效率，刻度在右。灰色的斜线是理想的线性加速比。
#import "common.typ": *
#show: base
#let sp = (1.00, 1.94, 1.89, 2.06, 1.93, 1.97, 2.05, 2.00)
#let ef = (1.00, 0.97, 0.63, 0.51, 0.39, 0.33, 0.29, 0.25)
#canvas(length: 1cm, {
  import draw: *
  let x(p) = 0.78 * (p - 1)
  let ys(v) = 0.55 * v                        // 加速比：每一倍 0.55 厘米
  let ye(v) = 2.2 * v                         // 效率：从 0 到 1 占 2.2 厘米
  // 坐标轴
  line((0, 0), (x(8) + 0.4, 0), stroke: 0.8pt + ink, mark: arrow(ink))
  line((0, 0), (0, 3.3), stroke: 0.8pt + ink, mark: arrow(ink))
  line((x(8), 0), (x(8), 3.3), stroke: 0.8pt + ink, mark: arrow(ink))
  for p in range(1, 9) {
    content((x(p), -0.12), anchor: "north", tiny[#p])
  }
  content((x(8) / 2, -0.45), anchor: "north", small[线程数])
  for v in (0, 1, 2, 3, 4) {
    line((-0.08, ys(v)), (0, ys(v)), stroke: 0.7pt + ink)
    content((-0.14, ys(v)), anchor: "east", tiny[#v])
  }
  content((-0.1, 3.3), anchor: "south-east", small[加速比])
  for v in (0.25, 0.5, 0.75, 1.0) {
    line((x(8), ye(v)), (x(8) + 0.08, ye(v)), stroke: 0.7pt + ink)
    content((x(8) + 0.14, ye(v)), anchor: "west", tiny[#calc.round(v * 100)%])
  }
  content((x(8) + 0.1, 3.3), anchor: "south-west", small[效率])
  // 理想的线性加速比
  line((x(1), ys(1)), (x(8), ys(8)), stroke: (dash: "dotted", paint: luma(150)))
  content((x(5) + 0.1, ys(5.0)), anchor: "west", tiny(text(fill: luma(120))[理想：$S_P = P$]))
  // 效率
  for i in range(7) {
    line((x(i + 1), ye(ef.at(i))), (x(i + 2), ye(ef.at(i + 1))),
      stroke: (dash: "dashed", paint: warn, thickness: 0.9pt))
  }
  for i in range(8) { circle((x(i + 1), ye(ef.at(i))), radius: 0.045, fill: warn, stroke: none) }
  // 加速比
  for i in range(7) {
    line((x(i + 1), ys(sp.at(i))), (x(i + 2), ys(sp.at(i + 1))), stroke: 1.2pt + accent)
  }
  for i in range(8) { circle((x(i + 1), ys(sp.at(i))), radius: 0.055, fill: accent, stroke: none) }
  content((x(2), ys(1.94) + 0.1), anchor: "south", tiny(text(fill: accent)[1.94]))
  content((x(4), ys(2.06) + 0.1), anchor: "south", tiny(text(fill: accent)[2.06]))
  content((x(8), ys(2.00) + 0.1), anchor: "south", tiny(text(fill: accent)[2.00]))
  // 标出两段增益
  line((x(1), 2.55), (x(2), 2.55), stroke: 0.8pt + accent,
    mark: (start: ">", end: ">", fill: accent, scale: 0.5))
  content((x(1.5), 2.62), anchor: "south", tiny(text(fill: accent)[1 到 2：快 1.94 倍]))
  line((x(2), 2.95), (x(4), 2.95), stroke: 0.8pt + warn,
    mark: (start: ">", end: ">", fill: warn, scale: 0.5))
  content((x(3), 3.02), anchor: "south", tiny(text(fill: warn)[2 到 4：只快 1.06 倍]))
  content((-0.7, -0.75), anchor: "north-west", box(width: 10.5cm, small[
    加速比在两条线程处就几乎到顶，因为本机的 4 个逻辑处理器只坐落在 2 个物理核上；
    第 3、4 条线程拿到的是同胞而不是新的核。效率一路下滑，到八条线程时只剩 25%。]))
})
