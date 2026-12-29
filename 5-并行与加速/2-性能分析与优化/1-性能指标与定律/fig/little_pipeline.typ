// 5.2.1 流水线延迟与吞吐解耦及利特尔定律在途并发硬件管道模型。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上半部：硬件传输管道几何关系 L = lambda * W
  content((8.7, 7.15), anchor: "center", small[稳态管道守恒 $L = lambda W$（填满管道需在途字节 $B_"flight" = "BW" times "RTT"$）])

  rect((1.6, 4.4), (15.8, 6.0), radius: 0.16, fill: accent.lighten(92%), stroke: 0.9pt + accent)
  for i in range(6) {
    let bx = 2.05 + i * 2.25
    boxnode(draw, (bx, 4.68), (bx + 1.80, 5.72),
      [#tiny[在途事务 #(i + 1)]],
      bg: accent.lighten(70%), c: accent, r: 0.08)
  }

  // 截面积 = 带宽 BW，管道长度 = 往返延迟 RTT
  line((1.15, 4.4), (1.15, 6.0), stroke: 0.8pt + ink, mark: biarrow(ink))
  content((1.15, 6.42), anchor: "center", tiny[截面：吞吐 $"BW"$])

  line((1.6, 3.92), (15.8, 3.92), stroke: 0.8pt + ink, mark: biarrow(ink))
  content((8.7, 3.50), anchor: "center", tiny[管道长度：单笔往返延迟 $"RTT"$（重叠并发提高吞吐而不缩短单笔延迟）])

  // 下半部：两张宽裕硬件实例对比卡 (每张宽 8.2 单位 = 6.4 cm)
  boxnode(draw, (0.2, 0.3), (8.4, 2.95),
    [CPU 访问 DDR5 主存 \ #v(2pt)
     #tiny[$"BW" = 100$ GB/s，$"RTT" = 80$ ns，需 $8000$ B 在途 \
      折合 $125$ 条 $64$ B 缓存行，远超单核缺失槽位]],
    bg: white, c: accent)

  boxnode(draw, (9.0, 0.3), (17.2, 2.95),
    [加速器访问 HBM3 显存 \ #v(2pt)
     #tiny[$"BW" = 3350$ GB/s，$"RTT" = 100$ ns，需 $335$ KB 在途 \
      逾两千六百笔并发事务，靠数万驻留线程掩盖延迟]],
    bg: gold.lighten(93%), c: gold)
})
