// 本机的两种向量宽度，以及五种写法的实测时间。数字由 ../code/v1.c 测得，
// 支持哪些向量扩展由 /proc/cpuinfo 的 flags 一行实测。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 两种寄存器宽度
  content((-0.15, 3.85), anchor: "east", small[xmm])
  for i in range(2) {
    unit(draw, (i * 1.1, 3.65), (i * 1.1 + 1.0, 4.05), small[64 位])
  }
  content((2.4, 3.85), anchor: "west", small[128 位，SSE2，本机支持])
  content((-0.15, 3.05), anchor: "east", small[ymm])
  for i in range(4) {
    unit(draw, (i * 1.1, 2.85), (i * 1.1 + 1.0, 3.25), small[64 位], new: true)
  }
  content((4.6, 3.05), anchor: "west", small[256 位，AVX2，本机支持])
  content((-0.15, 2.25), anchor: "east", small[zmm])
  rect((0, 2.05), (8.8, 2.45), radius: 0.06, stroke: (paint: warn, thickness: 0.8pt,
    dash: "dashed"), fill: warn.lighten(94%))
  content((4.4, 2.25), small(text(fill: warn)[512 位，AVX-512，本机的 flags 里没有这一项]))
  // 五种写法的时间条
  let bars = (
    ([标量], 0.0993, [1.00 倍], false),
    ([128 位两条车道], 0.0525, [1.89 倍], true),
    ([256 位四条车道], 0.0265, [3.74 倍], true),
    ([换成 FMA 指令], 0.0240, [4.14 倍], true),
    ([四个累加器轮流收], 0.0074, [13.42 倍], true),
  )
  for (i, b) in bars.enumerate() {
    let y = 1.45 - i * 0.33
    content((-0.15, y + 0.11), anchor: "east", small(b.at(0)))
    let w = b.at(1) / 0.0993 * 6.2
    rect((0, y), (w, y + 0.22), radius: 0.03,
      stroke: 0.5pt + if b.at(3) { accent } else { ink },
      fill: if b.at(3) { accent.lighten(70%) } else { grey })
    content((w + 0.12, y + 0.11), anchor: "west", small[#b.at(2)])
  }
  content((-2.6, -0.5), anchor: "north-west", note(9.8cm)[宽度翻倍时时间减半，这一段是车道数直接给的。再往下的两倍半不来自宽度：一条秦九韶链里前后两次乘加互相依赖，一轮只算一组时乘加部件大半时间在等上一步的结果，改成一轮同时算四组才填得满。])
})
