// 阿姆达尔常见情况优先准则、流水并行吞吐扩展、缓存局部性预测与冗余容错核心设计母题。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上半部：阿姆达尔常见情况优先定量对比条
  rect((0.3, 3.65), (17.3, 7.25), radius: 0.14, fill: soft, stroke: 0.85pt + ink)
  content((8.8, 6.78), anchor: "center",
    [*阿姆达尔常见情况优先（$f = 90%$ 提速 $100$ 倍，总加速 $9.17$ 倍 $< 10$ 倍上界）*])

  content((1.75, 5.75), anchor: "center", small[优化前 1.00])
  box_node(draw, (3.1, 5.32), (5.5, 6.18), small[10% 其余开销], fill_c: bad.lighten(90%), stroke_c: bad)
  box_node(draw, (5.5, 5.32), (16.8, 6.18), small[90% 矩阵运算热点], fill_c: accent.lighten(86%), stroke_c: accent)

  content((1.75, 4.45), anchor: "center", small[优化后 0.109])
  box_node(draw, (3.1, 4.02), (8.9, 4.88), small[10% 未加速部分占新耗时 91.7%], fill_c: bad.lighten(88%), stroke_c: bad)
  rect((8.9, 4.02), (9.65, 4.88), radius: 0.06, fill: accent.lighten(82%), stroke: 0.8pt + accent)
  content((9.9, 4.45), anchor: "west", small[0.9% 加速后矩阵乘])

  // 下半部：三大协同核心母题
  box_node(draw, (0.3, 0.35), (5.7, 3.15),
    [*流水与并行扩展*\ #small[重叠阶段并横向扩展算力\ 指令流水至万卡三维并行]],
    fill_c: white, stroke_c: ink)

  box_node(draw, (6.05, 0.35), (11.45, 3.15),
    [*局部性缓存与推测*\ #small[热点驻留快存、先猜后验\ 多级缓存、KV 缓存与投机]],
    fill_c: accent.lighten(91%), stroke_c: accent)

  box_node(draw, (11.8, 0.35), (17.3, 3.15),
    [*受控冗余与容错*\ #small[校验与副本掩蔽硬件失效\ ECC、多数派共识与检查点]],
    fill_c: white, stroke_c: ink)
})
