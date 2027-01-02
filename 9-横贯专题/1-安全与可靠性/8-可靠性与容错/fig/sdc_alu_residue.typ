// 图5：软错误、静默数据损坏穿透 ALU 盲区与模 15 算术残数拦截
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上半部：静默数据损坏穿透路径
  rect((0, 4.45), (17.8, 8.2), radius: 0.14, fill: slate_bg, stroke: 0.75pt + redc)
  content((8.9, 7.75), anchor: "center", text(fill: redc)[静默数据损坏（SDC）穿透 ALU 盲区路径])

  boxnode(draw, (0.4, 5.15), (4.2, 7.1),
    small(text(fill: blue)[缓存与寄存器\ 剥离 ECC 校验位]),
    bg: blue_bg, c: blue)
  line((4.2, 6.12), (5.0, 6.12), stroke: 0.85pt + slate, mark: arrow(slate))

  boxnode(draw, (5.0, 5.15), (10.7, 7.1),
    small(text(fill: redc)[无校验乘加器（ALU）\ 老化核 / 软错误算错 $plus.minus 2^k$]),
    bg: red_bg, c: redc)
  line((10.7, 6.12), (11.5, 6.12), stroke: 0.85pt + redc, mark: arrow(redc))

  boxnode(draw, (11.5, 5.15), (17.4, 7.1),
    small(text(fill: orange)[写回端重算新 ECC\ 错值获“合法身份”零告警]),
    bg: orange_bg, c: orange)

  content((8.9, 4.72), anchor: "center", tiny(text(fill: slate)[异或奇偶无法跨越进位链，存储 ECC 对算错失明]))

  // 下半部：模 15 算术残数旁路拦截
  rect((0, 0.0), (17.8, 3.95), radius: 0.14, fill: slate_bg, stroke: 0.75pt + green)
  content((8.9, 3.55), anchor: "center", text(fill: green)[反制：模 15 残数旁路与集群黄金巡检])

  boxnode(draw, (0.4, 0.55), (6.0, 3.0),
    small(text(fill: blue)[残数预测旁路\ $((a mod 15)(b mod 15) + c) mod 15$\ 4 位折叠无除法]),
    bg: blue_bg, c: blue)
  line((6.0, 1.78), (6.7, 1.78), stroke: 0.85pt + green, mark: arrow(green))

  boxnode(draw, (6.7, 0.55), (12.2, 3.0),
    small(text(fill: green)[残数核对拦截\ $plus.minus 2^k mod 15 in {1,2,4,8} != 0$\ 捕获全部单比特算错]),
    bg: green_bg, c: green)
  line((12.2, 1.78), (12.9, 1.78), stroke: 0.85pt + accent, mark: arrow(accent))

  boxnode(draw, (12.9, 0.55), (17.4, 3.0),
    small(text(fill: accent)[集群纵深猎杀\ ABFT 矩阵校验\ 黄金巡检隔离坏核]),
    bg: white, c: accent)
})
