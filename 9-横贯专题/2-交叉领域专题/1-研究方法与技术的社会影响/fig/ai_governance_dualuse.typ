// 大模型开放权重与闭源接口的双用途风险及分级治理框架
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 3.35), (8.55, 7.7), radius: 0.14, fill: slate_bg, stroke: 0.8pt + blue)
  content((4.275, 7.25), anchor: "center", text(fill: blue)[开放权重与开源许可])

  boxnode(draw, (0.4, 5.4), (8.15, 6.8),
    small(text(fill: green)[收益：白盒审计与科研复现\ 本地微调部署，防算力垄断]),
    bg: green_bg, c: green)
  boxnode(draw, (0.4, 3.7), (8.15, 5.1),
    small(text(fill: redc)[双用途风险：发布后不可撤回\ 低成本微调可剥离安全护栏]),
    bg: red_bg, c: redc)

  rect((9.05, 3.35), (17.6, 7.7), radius: 0.14, fill: slate_bg, stroke: 0.8pt + orange)
  content((13.325, 7.25), anchor: "center", text(fill: orange)[闭源云端接口服务])

  boxnode(draw, (9.45, 5.4), (17.2, 6.8),
    small(text(fill: blue)[收益：服务端实时护栏过滤\ 异常限流与漏洞热修补]),
    bg: blue_bg, c: blue)
  boxnode(draw, (9.45, 3.7), (17.2, 5.1),
    small(text(fill: orange)[局限：内部审查标准不透明\ 外部审计受阻与供应商绑定]),
    bg: orange_bg, c: orange)

  line((4.275, 3.35), (6.5, 2.55), stroke: 0.85pt + blue, mark: arrow(blue))
  line((13.325, 3.35), (11.1, 2.55), stroke: 0.85pt + orange, mark: arrow(orange))

  rect((0, 0), (17.6, 2.55), radius: 0.14, fill: green_bg, stroke: 0.85pt + green)
  content((8.8, 2.08), anchor: "center", text(fill: green)[分级风险治理与许可框架])
  boxnode(draw, (0.45, 0.32), (8.5, 1.62),
    small(text(fill: ink)[常规模型：开放权重 + 数据卡]),
    bg: white, c: green)
  boxnode(draw, (9.1, 0.32), (17.15, 1.62),
    small(text(fill: redc)[高危基座：独立红队 + 水印许可]),
    bg: white, c: redc)
})
