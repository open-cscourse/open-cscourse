// 布伦特定理算法级联与线程粗化两级归约开销对比。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：朴素全线程树形归约
  content((4.10, 7.15), anchor: "center", text(fill: org_s)[朴素全线程归约（$P = N, c = 1$）])
  box_node(draw, (0.25, 5.20), (7.95, 6.55),
    small[分配 $N$ 条线程并发驻留 SM], tone: "orange", bg: white)
  line((4.10, 5.20), (4.10, 4.50), stroke: 0.85pt + org_s, mark: arrow(org_s))
  box_node(draw, (0.25, 2.65), (7.95, 4.48),
    small[同步折半 $log_2 N$ 拍\ 后半程大批驻留线程空等屏障], tone: "orange", bg: white)
  line((4.10, 2.65), (4.10, 1.95), stroke: 0.85pt + org_s, mark: arrow(org_s))
  box_node(draw, (0.25, 0.25), (7.95, 1.92),
    small[线程步槽位乘积达 $Theta(N log N)$\ 相比串行开销膨胀 $log_2 N$ 倍], tone: "orange")

  // 右栏：布伦特级联线程粗化
  content((13.40, 7.15), anchor: "center", text(fill: grn_s)[布伦特级联粗化（$P = N / c, c = Theta(log N)$）])
  box_node(draw, (9.25, 5.20), (17.55, 6.55),
    small[第一级仅启动 $P$ 条线程跨步合并加载\ 每线程在私有寄存器串行累加 $c$ 项], tone: "green", bg: white)
  line((13.40, 5.20), (13.40, 4.50), stroke: 0.85pt + blue_s, mark: arrow(blue_s))
  box_node(draw, (9.25, 2.65), (17.55, 4.48),
    small[第二级仅对浓缩后的 $P$ 个局部和\ 执行共享内存连续折半与线程束洗牌], tone: "blue")
  line((13.40, 2.65), (13.40, 1.95), stroke: 0.85pt + grn_s, mark: arrow(grn_s))
  box_node(draw, (9.25, 0.25), (17.55, 1.92),
    small[总深度保持约 $2 log_2 N = Theta(log N)$\ 驻留槽位乘积压回渐近最优 $Theta(N)$], tone: "green")
})
