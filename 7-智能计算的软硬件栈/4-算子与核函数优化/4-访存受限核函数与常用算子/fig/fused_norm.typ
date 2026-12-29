// 未融合三核显存往返对比残差原位融合归一化单趟片外读写数据流。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：未融合三核串联
  content((4.15, 7.65), anchor: "center", text(fill: org_s)[未融合三核串联（7 至 9 趟 HBM 往返）])
  box_node(draw, (0.25, 5.80), (8.05, 7.15),
    small[核函数一从 HBM 读 $x, r$，写出新残差 $h$], tone: "orange", bg: white)
  line((4.15, 5.80), (4.15, 5.15), stroke: 0.8pt + org_s, mark: arrow(org_s))
  box_node(draw, (0.25, 3.80), (8.05, 5.12),
    small[核函数二从 HBM 重读 $h$，写出统计量], tone: "orange", bg: white)
  line((4.15, 3.80), (4.15, 3.15), stroke: 0.8pt + org_s, mark: arrow(org_s))
  box_node(draw, (0.25, 1.80), (8.05, 3.12),
    small[核函数三从 HBM 三读 $h, w$，写出输出 $y$], tone: "orange", bg: white)
  box_node(draw, (0.25, 0.25), (8.05, 1.45),
    small[中间激活反复落地 HBM 且产生三次启动空泡], tone: "orange")

  // 右栏：残差原位融合归一化
  content((13.40, 7.65), anchor: "center", text(fill: blue_s)[残差原位融合归一化（单趟读写下界）])
  box_node(draw, (9.25, 5.80), (17.55, 7.15),
    small[HBM 单趟合并读入 $x$、旧残差 $r$ 与权重 $w$], tone: "blue", bg: white)
  line((13.40, 5.80), (13.40, 5.15), stroke: 0.85pt + blue_s, mark: arrow(blue_s))
  box_node(draw, (9.25, 3.25), (17.55, 5.12),
    small[寄存器求 $h = x + r$ 常驻片上\ 线程束洗牌归并平方和或 Welford 三元组], tone: "blue")
  line((13.40, 3.25), (13.40, 2.60), stroke: 0.85pt + grn_s, mark: arrow(grn_s))
  box_node(draw, (9.25, 1.40), (17.55, 2.58),
    small[HBM 单趟合并写出新残差 $h$ 与输出 $y$], tone: "green", bg: white)
  box_node(draw, (9.25, 0.25), (17.55, 1.18),
    small[流量压至两读两写下界，仅启动 1 个核函数], tone: "green")
})
