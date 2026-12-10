// 深度学习是一条可微的链。stage 0 前向与反向，1 一层的账，2 梯度的连乘，3 优化器，4 三种形状，5 扩散。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)
#canvas(length: 0.8cm, {
  import draw: *
  let m = (end: ">", fill: ink, scale: 0.7)
  let ma = (end: ">", fill: accent, scale: 0.7)
  let mb = (end: ">", fill: bad, scale: 0.7)
  if stage == 0 {
    let labs = ([层 1], [层 2], [层 3], [层 4])
    for (k, l) in labs.enumerate() {
      let x = k * 3.2
      rect((x, -0.65), (x + 2.1, 0.65), radius: 0.12, stroke: 1.2pt + ink, fill: luma(245))
      content((x + 1.05, 0.22), l)
      content((x + 1.05, -0.3), text(size: 7.5pt)[参数 $theta_#(k + 1)$])
      line((x + 2.1, 0.3), (x + 3.2, 0.3), stroke: 1.3pt + ink, mark: m)
      line((x + 3.2, -0.3), (x + 2.1, -0.3), stroke: 1.3pt + accent, mark: ma)
      line((x + 1.05, -0.65), (x + 1.05, -1.5), stroke: 1.1pt + accent, mark: ma)
      content((x + 1.05, -1.85), text(size: 7.5pt, fill: accent)[$partial L slash partial theta_#(k + 1)$])
    }
    rect((12.8, -0.65), (14.9, 0.65), radius: 0.12, stroke: 1.3pt + ink, fill: accent.lighten(88%))
    content((13.85, 0), [损失 $L$])
    content((-1.4, 0.3), [输入 $x$])
    line((-0.5, 0.3), (0, 0.3), stroke: 1.3pt + ink, mark: m)
    content((5.2, 1.6), text(fill: ink)[前向：一层接一层算到一个数])
    line((11.2, 1.25), (12.6, 1.25), stroke: 1.3pt + ink, mark: m)
    content((5.6, -2.7), text(fill: accent)[反向：同一条链反着走一遍，顺路算出每个参数的偏导])
    line((12.6, -2.35), (11.2, -2.35), stroke: 1.3pt + accent, mark: ma)
  } else if stage == 1 {
    // 一层的账：激活乘权重，再过一个非线性
    rect((0, 0), (1.3, 2.6), stroke: 1.2pt + ink, fill: luma(245))
    content((0.65, 1.3), text(size: 8pt)[激活])
    content((0.65, -0.45), text(size: 7.5pt)[$B times d_"in"$])
    content((1.95, 1.3), text(size: 11pt)[$times$])
    rect((2.6, 0), (5.2, 2.6), stroke: 1.2pt + accent, fill: accent.lighten(88%))
    content((3.9, 1.45), text(size: 8pt, fill: accent)[权重 $W$])
    content((3.9, 0.95), text(size: 7.5pt, fill: accent)[$d_"in" times d_"out"$ 个数])
    content((5.85, 1.3), text(size: 11pt)[$=$])
    rect((6.5, 0), (9.1, 2.6), stroke: 1.2pt + ink, fill: luma(245))
    content((7.8, 1.3), text(size: 8pt)[输出])
    content((7.8, -0.45), text(size: 7.5pt)[$B times d_"out"$])
    line((9.1, 1.3), (9.9, 1.3), stroke: 1.3pt + ink, mark: m)
    circle((10.5, 1.3), radius: 0.55, stroke: 1.2pt + ink, fill: white)
    content((10.5, 1.3), text(size: 9pt)[$sigma$])
    line((11.05, 1.3), (11.9, 1.3), stroke: 1.3pt + ink, mark: m)
    content((12.9, 1.3), text(size: 8pt)[下一层])
    content((4.4, 3.4), text(size: 8.5pt)[读进 $d_"in" d_"out"$ 个权重，做 $2 B d_"in" d_"out"$ 次运算])
    content((4.4, -1.4), text(size: 8.5pt, fill: accent)[每读一个字节做 $B$ 次运算：批大小就是这一层的计算强度])
  } else if stage == 2 {
    // 梯度沿链连乘
    for k in range(6) {
      let x = k * 2.1
      rect((x, 0), (x + 1.5, 1.1), radius: 0.1, stroke: 1.2pt + ink, fill: luma(245))
      content((x + 0.75, 0.55), text(size: 8.5pt)[$times gamma$])
      if k < 5 { line((x + 2.1, 0.55), (x + 1.5, 0.55), stroke: 1.3pt + accent, mark: ma) }
    }
    line((12.5, 0.55), (12.05, 0.55), stroke: 1.3pt + accent, mark: ma)
    content((12.8, 0.55), anchor: "west", text(size: 8pt, fill: accent)[损失])
    content((-1.1, 0.55), text(size: 8pt, fill: accent)[梯度])
    line((0, 0.55), (-0.5, 0.55), stroke: 1.3pt + accent, mark: ma)
    content((5.3, 2.1), text(size: 8.5pt)[梯度每经过一层就乘一次这一层的放大倍数])
    content((5.3, -0.9), text(size: 8pt, fill: bad)[$0.8^50 approx 1.4 times 10^(-5)$，梯度消失])
    content((5.3, -1.6), text(size: 8pt, fill: bad)[$1.2^50 approx 9 times 10^3$，梯度爆炸])
    // 残差
    rect((3.0, -4.1), (7.6, -2.9), radius: 0.1, stroke: 1.2pt + ink, fill: luma(245))
    content((5.3, -3.5), text(size: 8.5pt)[$times gamma$])
    bezier((8.6, -3.5), (2.0, -3.5), (7.6, -1.9), (3.0, -1.9),
      stroke: 1.3pt + accent, mark: ma)
    content((5.3, -2.15), text(size: 8pt, fill: accent)[$times 1$])
    line((8.6, -3.5), (8.0, -3.5), stroke: 1.3pt + accent, mark: ma)
    content((9.9, -3.5), text(size: 8pt, fill: accent)[梯度])
    content((5.3, -4.8), text(size: 8.5pt)[残差连接给梯度留一条乘以 1 的捷径，放大倍数变成 $1 + gamma$])
  } else if stage == 3 {
    // 窄谷里的等高线与两条轨迹
    for (a, b) in ((4.2, 1.15), (2.9, 0.8), (1.6, 0.44), (0.5, 0.14)) {
      circle((0, 0), radius: (a, b), stroke: 0.8pt + luma(170))
    }
    circle((0, 0), radius: 0.07, fill: ink, stroke: none)
    content((0.1, -0.55), anchor: "west", text(size: 7.5pt)[最小值])
    let zig = ((-4.0, 0.75), (-3.5, -0.85), (-3.0, 0.78), (-2.5, -0.8), (-2.0, 0.7),
               (-1.5, -0.68), (-1.0, 0.5), (-0.6, -0.4), (-0.3, 0.22), (0, 0))
    line(..zig, stroke: 1.3pt + bad, mark: mb)
    bezier((-4.0, 0.75), (0, 0), (-2.2, 0.2), stroke: 1.3pt + accent, mark: ma)
    circle((-4.0, 0.75), radius: 0.09, fill: ink, stroke: none)
    content((-4.1, 1.15), anchor: "west", text(size: 7.5pt)[起点])
    content((-1.2, -1.75), text(size: 8pt, fill: bad)[朴素梯度下降：沿陡的方向来回震荡])
    content((2.6, 1.6), text(size: 8pt, fill: accent)[动量：把来回的分量抵消掉])
  } else if stage == 4 {
    // 三种形状
    let base = -4.6
    // 全连接
    content((base + 1.0, 3.3), text(size: 8.5pt)[全连接])
    for i in range(5) { for j in range(5) {
      line((base, 2.6 - i * 0.65), (base + 2.0, 2.6 - j * 0.65), stroke: 0.4pt + luma(180))
    } }
    for i in range(5) {
      circle((base, 2.6 - i * 0.65), radius: 0.12, fill: ink, stroke: none)
      circle((base + 2.0, 2.6 - i * 0.65), radius: 0.12, fill: ink, stroke: none)
    }
    content((base + 1.0, -0.8), text(size: 7.5pt)[每个输出连到每个输入])
    content((base + 1.0, -1.5), text(size: 7.5pt)[参数 $d_"in" d_"out"$ 个])
    // 卷积
    let c = 1.0
    content((c + 1.6, 3.3), text(size: 8.5pt)[卷积])
    for i in range(7) { circle((c + i * 0.54, 2.6), radius: 0.12, fill: ink, stroke: none) }
    for j in range(5) {
      circle((c + 0.54 + j * 0.54, 0.0), radius: 0.12, fill: ink, stroke: none)
      for t in range(3) {
        line((c + (j + t) * 0.54, 2.6), (c + 0.54 + j * 0.54, 0.0),
          stroke: 0.8pt + (accent, bad, ink).at(t))
      }
    }
    content((c + 1.6, -0.8), text(size: 7.5pt)[只连邻近的几个输入])
    content((c + 1.6, -1.5), text(size: 7.5pt)[三根同色的边是同一个权重])
    // 循环
    let r = 6.6
    content((r + 2.2, 3.3), text(size: 8.5pt)[循环])
    for k in range(3) {
      let x = r + k * 2.2
      rect((x, 1.0), (x + 1.5, 2.2), radius: 0.1, stroke: 1.2pt + accent, fill: accent.lighten(88%))
      content((x + 0.75, 1.6), text(size: 8pt, fill: accent)[同一层])
      if k < 2 { line((x + 1.5, 1.6), (x + 2.2, 1.6), stroke: 1.2pt + ink, mark: m) }
      line((x + 0.75, 0.35), (x + 0.75, 0.95), stroke: 1pt + ink, mark: m)
      content((x + 0.75, 0.05), text(size: 7.5pt)[$x_#(k + 1)$])
    }
    content((r + 2.2, -0.8), text(size: 7.5pt)[同一层沿时间重复])
    content((r + 2.2, -1.5), text(size: 7.5pt)[后一步要等前一步算完])
  } else if stage == 5 {
    let pts = ((0.22, 0.25), (0.72, 0.85), (0.4, 1.35), (1.0, 0.45), (0.6, 0.6), (1.28, 1.2),
               (0.85, 1.5), (1.4, 0.75), (0.3, 0.95), (1.15, 1.6), (1.55, 1.45), (0.5, 1.7),
               (1.6, 0.3), (0.95, 1.05), (1.45, 1.05), (0.2, 1.55))
    for k in range(5) {
      let x = k * 3.0
      rect((x, 0), (x + 1.8, 1.8), stroke: 1.1pt + ink, fill: luma(248))
      let n = (16, 11, 7, 3, 0).at(k)
      for i in range(n) {
        let p = pts.at(i)
        circle((x + p.at(0), p.at(1)), radius: 0.07, fill: luma(120), stroke: none)
      }
      if k == 4 {
        circle((x + 0.9, 0.9), radius: 0.55, stroke: 1.2pt + accent, fill: accent.lighten(80%))
      }
      if k < 4 {
        line((x + 1.8, 0.9), (x + 3.0, 0.9), stroke: 1.3pt + accent, mark: ma)
      }
    }
    content((-0.9, 0.9), text(size: 8pt)[噪声])
    content((13.6, 0.9), anchor: "west", text(size: 8pt)[图像])
    content((6.0, 2.6), text(size: 8.5pt, fill: accent)[每一步调用同一个网络，只去掉一点噪声])
    content((6.0, -0.9), text(size: 8.5pt)[训练很稳，代价与步数成正比])
  }
})
