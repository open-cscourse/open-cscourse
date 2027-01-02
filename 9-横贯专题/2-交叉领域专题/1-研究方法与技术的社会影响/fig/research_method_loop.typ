// 计算机系统实证研究闭环与效度威胁核验
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 7.5), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 7.02), anchor: "center", text(fill: accent)[实证研究流程与效度威胁核验])

  boxnode(draw, (0.4, 4.3), (4.1, 6.45),
    small(text(fill: blue)[1. 可证伪假设\ 定位真实瓶颈\ 明确因果方向]),
    bg: blue_bg, c: blue)
  line((4.1, 5.38), (4.65, 5.38), stroke: 0.85pt + blue, mark: arrow(blue))

  boxnode(draw, (4.65, 4.3), (8.55, 6.45),
    small(text(fill: accent)[2. 公平基准\ 同等调优基线\ $2^k$ 正交消融]),
    bg: white, c: accent)
  line((8.55, 5.38), (9.1, 5.38), stroke: 0.85pt + accent, mark: arrow(accent))

  boxnode(draw, (9.1, 4.3), (13.0, 6.45),
    small(text(fill: orange)[3. 效度排查\ 扫过失效拐点\ 计入预处理]),
    bg: orange_bg, c: orange)
  line((13.0, 5.38), (13.55, 5.38), stroke: 0.85pt + orange, mark: arrow(orange))

  boxnode(draw, (13.55, 4.3), (17.2, 6.45),
    small(text(fill: green)[4. 可复现评审\ 锁频绑核置信度\ 容器制品核验]),
    bg: green_bg, c: green)

  boxnode(draw, (0.4, 0.45), (5.7, 3.25),
    small(text(fill: redc)[内部效度威胁\ 稻草人基线虚高\ 遗漏重排传输]),
    bg: red_bg, c: redc)

  boxnode(draw, (6.1, 0.45), (11.5, 3.25),
    small(text(fill: orange)[外部效度威胁\ 挑樱桃选规模\ 掩盖缓存溢出]),
    bg: orange_bg, c: orange)

  boxnode(draw, (11.9, 0.45), (17.2, 3.25),
    small(text(fill: green)[统计复现保障\ 多随机种子 $95\%$ 区间\ 开源一键重绘]),
    bg: green_bg, c: green)

  line((6.6, 4.3), (3.05, 3.25), stroke: (paint: redc, thickness: 0.75pt, dash: "dashed"), mark: arrow(redc))
  line((11.05, 4.3), (8.8, 3.25), stroke: (paint: orange, thickness: 0.75pt, dash: "dashed"), mark: arrow(orange))
  line((15.35, 4.3), (14.55, 3.25), stroke: (paint: green, thickness: 0.75pt, dash: "dashed"), mark: arrow(green))
})
