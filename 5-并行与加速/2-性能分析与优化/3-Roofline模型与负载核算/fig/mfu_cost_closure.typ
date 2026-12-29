#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  let W = 16.75
  content((0.0, 7.05), anchor: "west", small[H100 半精度峰值 989 TFLOP/s 口径拆解])

  let w1 = 6.55
  let w2 = 3.10
  box_card(draw, (0.0, 5.05), (w1, 6.65),
    [#text(fill: okcol)[MFU = 40.0%] \ #v(3pt)
     #tiny[最小运算 $6 N D_"step"$（395.6 TFLOP/s）]],
    bg: okcol.lighten(91%), c: okcol, w: 0.85pt)

  box_card(draw, (w1, 5.05), (w1 + w2, 6.65),
    [#text(fill: gold)[重计算 13.3%] \ #v(3pt)
     #tiny[额外前向 $2 N D_"step"$]],
    bg: gold.lighten(91%), c: gold, w: 0.85pt)

  box_card(draw, (w1 + w2, 5.05), (W, 6.65),
    [#text(fill: bad)[未兑现损耗 46.7%（461.5 TFLOP/s）] \ #v(3pt)
     #tiny[访存受限、通信暴露与流水气泡]],
    bg: bad.lighten(93%), c: bad, w: 0.85pt)

  line((0.0, 4.72), (w1 + w2, 4.72), stroke: 0.9pt + accent)
  line((0.0, 4.72), (0.0, 4.94), stroke: 0.9pt + accent)
  line((w1 + w2, 4.72), (w1 + w2, 4.94), stroke: 0.9pt + accent)
  content((0.0, 4.32), anchor: "west",
    tiny(text(fill: accent)[HFU = 53.3%（计入重算，无谓重算会虚高 HFU 却拉低 MFU）]))

  let bw = 3.84
  let bgap = 0.463
  let steps = (
    (0, [总运算量], [$700$ 亿参数 $times 15$ 万亿词元 \ $C = 6 N D$ \ $6.30 times 10^24$ FLOP], accent),
    (1, [总加速卡时], [单卡实得 $395.6$ TFLOP/s \ 需 $442$ 万 H100 卡时 \ 提至五成省 $88.5$ 万], okcol),
    (2, [集群工期], [$8192$ 卡满载运行 \ 墙钟周期 $22.5$ 天 \ 与 MFU 成反比], purple),
    (3, [电耗与租金], [整机 $1.05$ kW 乘 PUE $1.25$ \ 耗电 $5.81$ GWh \ 租金 $1106$ 万美元], gold),
  )

  for (idx, title, detail, col) in steps {
    let x = idx * (bw + bgap)
    box_card(draw, (x, 0.45), (x + bw, 3.65),
      [#text(fill: col)[#title] \ #v(4pt) #tiny(detail)],
      bg: col.lighten(93%), c: col, w: 0.85pt)
    if idx < 3 {
      line((x + bw + 0.05, 2.05), ((idx + 1) * (bw + bgap) - 0.05, 2.05),
        stroke: 0.9pt + ink, mark: arrow(ink))
    }
  }
})
