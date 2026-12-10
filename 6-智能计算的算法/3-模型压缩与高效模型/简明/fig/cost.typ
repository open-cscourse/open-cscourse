// 压缩都在改同一张权重矩阵的两张账。stage 0 四个旋钮，1 量化，2 稀疏的形状，3 蒸馏，4 深度可分离卷积，5 端侧的内存墙。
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
  let grid6(x0, y0, c, n, keep) = {
    for i in range(n) { for j in range(n) {
      rect((x0 + j * c, y0 - i * c), (x0 + (j + 1) * c, y0 - (i + 1) * c),
        fill: if keep(i, j) { accent.lighten(55%) } else { white }, stroke: 0.5pt + luma(185))
    } }
  }
  if stage == 0 {
    grid6(5.6, 3.0, 0.5, 6, (i, j) => true)
    content((7.1, -0.75), text(size: 8pt)[一层的权重])
    content((7.1, 4.6), text(size: 8.5pt)[运算次数是参数个数乘批大小的两倍])
    content((7.1, 5.3), text(size: 8.5pt)[搬运的字节数是参数个数乘每个数的位宽])
    let knobs = (
      (0.6, 3.1, [量化], [每个数用更少的位], (5.4, 2.4)),
      (13.6, 3.1, [剪枝], [一部分数变成零], (8.8, 2.4)),
      (0.6, 0.3, [换结构], [根本不需要这么多数], (5.4, 0.9)),
      (13.6, 0.3, [蒸馏], [换一个小模型，用大的教], (8.8, 0.9)),
    )
    for (x, y, name, desc, target) in knobs {
      content((x, y + 0.35), text(fill: accent, weight: "bold", name))
      content((x, y - 0.25), text(size: 7.5pt, desc))
      line((x + (if x < 7 { 2.1 } else { -2.1 }), y), target, stroke: 1.1pt + accent, mark: ma)
    }
    content((7.1, -1.8), text(size: 8.5pt)[省下来的是不是瓶颈，硬件认不认这个形状，精度能不能补回来])
  } else if stage == 1 {
    // 量化的格子
    line((0, 0), (7.0, 0), stroke: 1.1pt + ink)
    for k in range(15) {
      let x = 0.25 + k * 0.464
      line((x, -0.16), (x, 0.16), stroke: 1pt + ink)
    }
    let vals = (0.42, 0.95, 1.31, 1.88, 2.35, 2.72, 3.25, 3.81, 4.18, 4.74, 5.26, 5.95, 6.4)
    for (k, v) in vals.enumerate() {
      let y = 1.0 + 0.32 * calc.rem(k, 3)
      circle((v, y), radius: 0.09, fill: accent, stroke: none)
      let near = 0.25 + calc.round((v - 0.25) / 0.464) * 0.464
      line((v, y - 0.14), (near, 0.25), stroke: 0.7pt + accent)
    }
    content((3.5, 2.4), text(size: 8pt, fill: accent)[一组浮点数])
    content((3.5, -0.75), text(size: 8pt)[等距的整数格子，格距由这组数的最大值定])
    content((-0.2, 0), anchor: "east", text(size: 8pt)[$-127$])
    content((7.2, 0), anchor: "west", text(size: 8pt)[$+127$])
    // 离群值
    let ox = 10.2
    let hs = (0.5, 0.42, 0.6, 3.2, 0.38, 0.55, 0.47, 0.52)
    for (k, h) in hs.enumerate() {
      rect((ox + k * 0.52, 0), (ox + k * 0.52 + 0.38, h),
        fill: if h > 1 { bad.lighten(45%) } else { accent.lighten(55%) },
        stroke: 0.7pt + (if h > 1 { bad } else { accent }))
    }
    line((ox - 0.3, 0), (ox + 4.3, 0), stroke: 1pt + ink)
    content((ox + 2.0, -0.6), text(size: 8pt)[各个通道的最大幅值])
    content((ox + 1.4, 3.1), anchor: "east", text(size: 7.5pt, fill: bad)[一个离群通道\ 把格距撑大几十倍])
    content((ox + 2.0, -1.5), text(size: 8pt)[按通道或按小组各给一个格距就能躲开])
  } else if stage == 2 {
    let labs = (
      (0.0, [随机的零], [硬件照样要按稠密算], false),
      (5.6, [每四个里留两个], [张量核心支持，最高快一倍], false),
      (11.2, [整列都去掉], [相当于换一个更小的矩阵], true),
    )
    for (k, r) in labs.enumerate() {
      let (x, t, s, _) = r
      let keep = if k == 0 {
        (i, j) => calc.rem(i * 5 + j * 3 + 1, 7) > 2
      } else if k == 1 {
        (i, j) => calc.rem(j, 4) == calc.rem(i, 2) or calc.rem(j, 4) == 3
      } else {
        (i, j) => calc.rem(j, 2) == 0
      }
      grid6(x, 3.0, 0.5, 8, keep)
      content((x + 2.0, 3.6), text(size: 8.5pt, t))
      content((x + 2.0, -1.5), text(size: 7.5pt, s))
    }
    content((7.2, -2.4), text(size: 8.5pt)[去掉的数一样多，只有后两种能变成时间上的收益])
  } else if stage == 3 {
    let cats = ([猫], [虎], [狗], [车], [船])
    let hard = (1.0, 0, 0, 0, 0)
    let soft = (0.70, 0.21, 0.07, 0.015, 0.005)
    for (k, h) in hard.enumerate() {
      rect((k * 0.8, 0), (k * 0.8 + 0.55, h * 2.6), fill: luma(220), stroke: 0.8pt + ink)
      content((k * 0.8 + 0.28, -0.4), text(size: 8pt, cats.at(k)))
    }
    line((-0.3, 0), (4.3, 0), stroke: 1pt + ink)
    content((1.9, 3.2), text(size: 8.5pt)[标注给的独热标签])
    let ox = 6.4
    for (k, h) in soft.enumerate() {
      rect((ox + k * 0.8, 0), (ox + k * 0.8 + 0.55, h * 2.6), fill: accent.lighten(55%), stroke: 0.8pt + accent)
      content((ox + k * 0.8 + 0.28, -0.4), text(size: 8pt, cats.at(k)))
    }
    line((ox - 0.3, 0), (ox + 4.3, 0), stroke: 1pt + ink)
    content((ox + 1.9, 3.2), text(size: 8.5pt, fill: accent)[老师输出的软概率])
    content((ox + 1.9, -1.2), text(size: 8pt, fill: accent)[“猫更像虎而不像车”，这些关系是独热标签里没有的])
  } else if stage == 4 {
    // 标准卷积
    rect((0, 0), (4.2, 2.0), radius: 0.12, stroke: 1.2pt + ink, fill: luma(240))
    content((2.1, 1.25), text(size: 8.5pt)[既混空间又混通道])
    content((2.1, 0.6), text(size: 8pt)[$k^2 C_"in" C_"out"$])
    content((2.1, 2.5), text(size: 8.5pt)[标准卷积])
    content((4.9, 1.0), text(size: 13pt)[$arrow.r$])
    // 深度可分离
    rect((5.6, 0), (8.8, 2.0), radius: 0.12, stroke: 1.2pt + accent, fill: accent.lighten(90%))
    content((7.2, 1.25), text(size: 8pt, fill: accent)[各通道各自混空间])
    content((7.2, 0.6), text(size: 8pt, fill: accent)[$k^2 C_"in"$])
    content((9.25, 1.0), text(size: 11pt)[$+$])
    rect((9.7, 0), (12.9, 2.0), radius: 0.12, stroke: 1.2pt + accent, fill: accent.lighten(90%))
    content((11.3, 1.25), text(size: 8pt, fill: accent)[逐点只混通道])
    content((11.3, 0.6), text(size: 8pt, fill: accent)[$C_"in" C_"out"$])
    content((9.25, 2.5), text(size: 8.5pt, fill: accent)[深度可分离卷积])
    content((6.4, -0.9), text(size: 8.5pt)[代价之比是 $1 slash C_"out" + 1 slash k^2$，取 $k = 3$、$C_"out" = 256$ 时约为九分之一])
  } else if stage == 5 {
    // 逐层的激活内存
    let hs = (3.2, 2.9, 2.0, 1.9, 1.2, 1.1, 0.75, 0.7, 0.45, 0.4, 0.3, 0.28)
    line((0, 0), (0, 3.9), stroke: 1pt + ink)
    line((0, 0), (7.4, 0), stroke: 1pt + ink)
    for (k, h) in hs.enumerate() {
      rect((0.25 + k * 0.58, 0), (0.25 + k * 0.58 + 0.42, h), fill: accent.lighten(60%), stroke: 0.7pt + accent)
    }
    content((3.7, -0.65), text(size: 8pt)[从输入到输出的各层])
    content((-0.35, 2.0), anchor: "east", text(size: 8pt)[这一层要同时\ 放下的激活])
    line((0, 1.55), (7.4, 1.55), stroke: (paint: bad, thickness: 1.2pt, dash: "dashed"))
    content((7.6, 1.55), anchor: "west", text(size: 8pt, fill: bad)[片上 SRAM 的上限])
    content((2.6, 3.5), anchor: "west", text(size: 8pt, fill: bad)[前几层分辨率最高，峰值出现在这里])
    content((3.7, -1.5), text(size: 8.5pt)[参数能放进 Flash，决定模型跑不跑得起来的是这个峰值])
  }
})
