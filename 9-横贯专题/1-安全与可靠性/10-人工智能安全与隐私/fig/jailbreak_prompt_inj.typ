// 大模型越狱绕过与直接/间接提示注入双通道对比
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 3.85), (17.6, 7.25), radius: 0.14, fill: slate_bg, stroke: 0.75pt + orange)
  content((8.8, 6.82), anchor: "center", text(fill: orange)[直接越狱与直接注入：攻击者即当前用户])

  boxnode(draw, (0.4, 4.3), (4.6, 6.2),
    small(text(fill: orange)[恶意用户输入\ GCG 离散后缀\ 编码 / 角色诱导]),
    bg: orange_bg, c: orange)
  line((4.6, 5.25), (5.5, 5.25), stroke: 0.9pt + orange, mark: arrow(orange))

  boxnode(draw, (5.5, 4.3), (11.2, 6.2),
    small(text(fill: purple)[表层拒答抑制面\ 仅压低高频明文概率\ 未擦除底层危险知识]),
    bg: purple_bg, c: purple)
  line((11.2, 5.25), (12.1, 5.25), stroke: 0.9pt + redc, mark: arrow(redc))

  boxnode(draw, (12.1, 4.3), (17.2, 6.2),
    small(text(fill: redc)[表层对齐失守\ 泄露系统提示\ 或输出违规细则]),
    bg: red_bg, c: redc)

  rect((0.0, 0.0), (17.6, 3.5), radius: 0.14, fill: slate_bg, stroke: 0.75pt + redc)
  content((8.8, 3.08), anchor: "center", text(fill: redc)[间接注入：无硬件 NX，外部数据劫持智能体])

  boxnode(draw, (0.4, 0.45), (3.4, 2.5),
    small(text(fill: blue)[系统提示 +\ 用户指令]),
    bg: blue_bg, c: blue)
  content((3.7, 1.48), anchor: "center", text(fill: ink)[+])

  boxnode(draw, (4.0, 0.45), (7.6, 2.5),
    small(text(fill: redc)[外部网页 / 邮件\ 隐藏恶意指令]),
    bg: red_bg, c: redc)
  line((7.6, 1.48), (8.4, 1.48), stroke: 0.9pt + redc, mark: arrow(redc))

  boxnode(draw, (8.4, 0.45), (12.1, 2.5),
    small(text(fill: purple)[扁平词元拼接\ 指令数据混同]),
    bg: purple_bg, c: purple)
  line((12.1, 1.48), (12.9, 1.48), stroke: 0.9pt + redc, mark: arrow(redc))

  boxnode(draw, (12.9, 0.45), (17.2, 2.5),
    small(text(fill: redc)[困惑的代理人\ 越权工具调用\ 或图片外链泄密]),
    bg: red_bg, c: redc)
})
