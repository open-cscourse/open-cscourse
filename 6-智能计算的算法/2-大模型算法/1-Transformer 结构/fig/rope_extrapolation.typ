#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  line((4.6, 6.35), (11.1, 6.35), stroke: 1.2pt + accent)
  content((7.85, 6.72), anchor: "center", tiny(text(fill: accent)[预训练窗口 $[0, L_0]$]))
  line((11.1, 6.35), (17.4, 6.35), stroke: (paint: bad, thickness: 1.2pt, dash: "dashed"))
  content((14.25, 6.72), anchor: "center", tiny(text(fill: bad)[外推窗口 $(L_0, s L_0]$]))
  line((11.1, 0.3), (11.1, 6.55), stroke: (paint: ink.lighten(45%), thickness: 0.7pt, dash: "dotted"))

  box_node(draw, (0.2, 4.35), (4.2, 5.75), small[直接位置外推 \ $m in [0, s L_0]$], warn: true)
  box_node(draw, (4.6, 4.35), (10.9, 5.75), tiny[高低频相位均在已训练弧段], bg: white)
  box_node(draw, (11.3, 4.35), (17.5, 5.75), tiny[低频长波长转入陌生相位 \ 注意力失衡致困惑度激增], warn: true)

  box_node(draw, (0.2, 2.35), (4.2, 3.75), small[线性位置内插 \ $m' = m slash s$], bg: white)
  box_node(draw, (4.6, 2.35), (10.9, 3.75), tiny[全频段拉回 $[0, L_0]$ 安全区 \ 高频步长挤压 $s$ 倍致局部变钝], warn: true)
  line((16.8, 3.05), (11.3, 3.05), stroke: 0.85pt + ink, mark: arrow(ink))
  content((14.3, 3.42), anchor: "center", tiny[位置整体压缩 $1 slash s$])

  box_node(draw, (0.2, 0.35), (4.2, 1.80), small[NTK / YaRN \ $B' = B s^(d_k / (d_k - 2))$], hi: true)
  box_node(draw, (4.6, 0.35), (10.9, 1.80), tiny[高频短波长保原步长 $theta_i$ \ 守护邻近字词分辨精度], ok: true)
  box_node(draw, (11.3, 0.35), (17.5, 1.80), tiny[低频拉伸波长入安全区 \ 配注意力温度修正防熵增], hi: true)
})
