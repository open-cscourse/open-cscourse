// 第 5 步：四个核各带自己的便笺与阵列，共用一个片外端口。蓝色是这一步新加入的部分。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 四个核
  for i in range(4) {
    let x = 0.4 + i * 2.5
    rect((x, 2.6), (x + 2.1, 4.3), stroke: 1pt + ink, radius: 0.12, fill: white)
    content((x + 1.05, 4.16), anchor: "north", small[核 #i])
    unit(draw, (x + 0.15, 3.35), (x + 1.95, 3.85), small[便笺 160 KiB])
    unit(draw, (x + 0.15, 2.7), (x + 1.95, 3.2), small[16×16 阵列])
    line((x + 1.05, 2.6), (x + 1.05, 2.2), stroke: 0.9pt + accent, mark: (start: ">", end: ">",
      fill: accent, scale: 0.5))
  }
  // 共享的片外端口
  rect((0.4, 1.7), (10.0, 2.2), fill: accent.lighten(80%), stroke: 1pt + accent, radius: 0.1)
  content((5.2, 1.95), small(text(fill: accent.darken(20%))[共享的片外端口，一共 16 字节每周期]))
  unit(draw, (4.0, 0.75), (6.4, 1.3), [片外主存])
  line((5.2, 1.7), (5.2, 1.3), stroke: 0.9pt + accent, mark: (start: ">", end: ">",
    fill: accent, scale: 0.5))
  content((0.4, 0.5), anchor: "north-west", small[
    每个核自己发搬运指令和矩阵指令，按输出通道或者输出位置分到一份活，四份活共用一个端口。])
})
