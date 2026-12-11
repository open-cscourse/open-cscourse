// 矩阵与向量的配比：昇腾 910A 把两类单元放在同一个核里，910B 起把它们拆成两种核按比例配置。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((3.2, 4.5), strong(small[昇腾 910A，一个核里两类单元都有]))
  for k in range(8) {
    let x = 0.4 + k * 0.76
    rect((x, 2.6), (x + 0.64, 3.6), radius: 0.06, stroke: 0.7pt + accent, fill: accent.lighten(92%))
    rect((x + 0.06, 3.02), (x + 0.58, 3.52), fill: accent.lighten(70%), stroke: 0.4pt + accent)
    content((x + 0.32, 3.27), text(size: 5pt)[矩阵])
    rect((x + 0.06, 2.68), (x + 0.58, 2.96), fill: luma(225), stroke: 0.4pt + ink)
    content((x + 0.32, 2.82), text(size: 4.5pt)[向量])
  }
  content((3.2, 2.2), text(size: 5.5pt)[32 个这样的核])
  content((3.2, 1.6), text(size: 5.5pt)[向量的 FP32 吞吐与矩阵的 FP16 吞吐之比是 1 比 128])
  content((10.2, 4.5), strong(small[昇腾 910B，两类单元拆成两种核]))
  for k in range(4) {
    let x = 7.0 + k * 0.76
    rect((x, 3.02), (x + 0.64, 3.6), radius: 0.06, stroke: 0.7pt + accent, fill: accent.lighten(70%))
    content((x + 0.32, 3.31), text(size: 5pt)[矩阵])
  }
  for k in range(8) {
    let x = 10.3 + k * 0.42
    rect((x, 3.02), (x + 0.34, 3.6), radius: 0.06, stroke: 0.5pt + ink, fill: luma(225))
    content((x + 0.17, 3.31), text(size: 4.5pt)[向])
  }
  content((8.5, 2.6), text(size: 5.5pt)[20 个矩阵核])
  content((12.0, 2.6), text(size: 5.5pt)[40 个向量核])
  content((10.2, 1.6), text(size: 5.5pt)[同一个比值变成 1 比 32])
  line((6.65, 1.3), (6.65, 4.3), stroke: (dash: "dotted", paint: luma(170), thickness: 0.6pt))
})
