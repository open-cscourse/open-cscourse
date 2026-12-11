// 第 4 步：同一层卷积在云端配置与端侧配置下的周期数与利用率，数据由 ../code/t4.c 测得。
// 端侧配置是 32×32 的阵列、4 字节每周期的片外带宽、512 KiB 统一缓冲区与 64 KiB 累加器。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let u = 7.4 / 93068
  let x0 = 3.0
  let rows = (
    ([云端配置，32 位], 17205, 5255, 0.0064, luma(215)),
    ([端侧配置，32 位], 93068, 90752, 0.0758, warn.lighten(55%)),
    ([端侧配置，8 位], 23520, 22688, 0.3000, accent.lighten(65%)),
    ([端侧配置，8 位并融合算子], 9840, 9216, 0.7171, accent.lighten(30%)),
  )
  for (i, (name, cyc, dma, util, col)) in rows.enumerate() {
    let y = 2.7 - i * 0.72
    content((x0 - 0.15, y + 0.23), anchor: "east", text(size: 6.5pt, name))
    rect((x0, y), (x0 + cyc * u, y + 0.46), fill: col, stroke: 0.4pt + ink)
    rect((x0, y), (x0 + dma * u, y + 0.46), fill: none, stroke: (paint: ink, thickness: 0.9pt,
      dash: "dashed"))
    content((x0 + cyc * u + 0.12, y + 0.23), anchor: "west", text(size: 6pt)[
      #cyc 拍，利用率 #calc.round(util * 100, digits: 1) %])
  }
  line((x0, -0.25), (x0 + 93068 * u, -0.25), stroke: 0.8pt + ink, mark: arrow(ink))
  for c in (0, 30000, 60000, 90000) {
    line((x0 + c * u, -0.25), (x0 + c * u, -0.37), stroke: 0.7pt + ink)
    content((x0 + c * u, -0.45), anchor: "north", text(size: 6pt)[#c])
  }
  content((x0 + 93068 * u + 0.1, -0.25), anchor: "west", small[周期])
  content((0.0, -0.95), anchor: "north-west", small[
    虚线框是片外端口被占住的拍数。云端那台机器同样量化并融合之后要 12551 拍，\
    乘加单元多 64 倍反而更慢。])
})
