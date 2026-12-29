// 标准反向全量激活驻留与分段检查点重计算的显存生命周期对比
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  let bw = 1.66
  let step = 2.13

  // 上泳道：标准反向模式 O(L) 激活显存
  rect((0.0, 3.70), (17.6, 6.35), radius: 0.16, fill: slate-f, stroke: 0.8pt + orange-s)
  content((8.80, 5.90), text(fill: orange-s)[标准反向模式（全量驻留 $L$ 层前向激活，峰值显存 $O(L)$）])

  for i in range(8) {
    let x = 0.40 + i * step
    card(draw, (x, 4.15), (x + bw, 5.35),
      tiny[层 #(i + 1)\ 常驻显存],
      bg: orange-f, c: orange-s)
    if i < 7 {
      line((x + bw, 4.75), (x + step, 4.75), stroke: 0.8pt + slate-s, mark: arrow(slate-s))
    }
  }

  // 下泳道：分段检查点重计算 O(sqrt(L)) 激活显存
  rect((0.0, 0.0), (17.6, 3.30), radius: 0.16, fill: slate-f, stroke: 0.8pt + blue-s)
  content((8.80, 2.86), text(fill: blue-s)[分段检查点重计算（仅驻留段首检查点，峰值显存 $ceil.l L / k ceil.r + k = O(sqrt(L))$）])

  for i in range(8) {
    let x = 0.40 + i * step
    let ckpt = (i == 0 or i == 3 or i == 6)
    card(draw, (x, 1.35), (x + bw, 2.45),
      tiny(if ckpt [层 #(i + 1)\ 检查点] else [层 #(i + 1)\ 即释放]),
      bg: if ckpt { blue-f } else { white },
      c: if ckpt { blue-s } else { slate-s })
    if i < 7 {
      line((x + bw, 1.90), (x + step, 1.90), stroke: 0.8pt + slate-s, mark: arrow(slate-s))
    }
  }

  // 局部前向重算虚线路径（从层 4 检查点重建层 5、6）
  let x4 = 0.40 + 3 * step + bw / 2
  let x6 = 0.40 + 5 * step + bw / 2
  line((x4, 1.35), (x4, 0.82), (x6, 0.82), (x6, 1.35),
       stroke: (paint: green-s, thickness: 0.9pt, dash: "dashed"), mark: arrow(green-s))
  content(((x4 + x6) / 2, 0.42),
    tiny(text(fill: green-s)[反向进入该区段时从层 4 检查点局部重跑前向以重建层 5、6 激活]))
})
