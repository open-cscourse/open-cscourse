// 9.1.3 访问控制矩阵对偶拆分、ACL 困惑代理人漏洞与 Capability 显式凭证防御。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 顶部对偶总括框
  boxnode(draw, (0.0, 5.8), (17.2, 7.3),
    [访问控制矩阵：按列附客体为 ACL，按行持主体为 Capability],
    bg: blue_f, c: blue_s)

  // 左栏：ACL 环境权限诱发困惑代理人
  rect((0.0, 0.0), (8.3, 5.3), radius: 0.16, fill: orange_f.lighten(55%), stroke: 0.85pt + orange_s)
  content((4.15, 4.85), anchor: "center", text(fill: orange_s)[按列 ACL 与困惑代理人漏洞])

  boxnode(draw, (0.4, 3.1), (3.4, 4.4),
    [低权调用者 \ #small[无账单写权]],
    bg: white, c: grey_s)

  boxnode(draw, (4.8, 3.1), (7.9, 4.4),
    [高权编译服务 \ #small[具环境写账单权]],
    bg: orange_f, c: orange_s)

  line((3.4, 3.75), (4.8, 3.75), stroke: 0.85pt + orange_s, mark: arrow(orange_s))
  content((4.1, 4.15), anchor: "center", small(text(fill: orange_s)[传账单路径]))

  boxnode(draw, (0.4, 0.4), (7.9, 2.3),
    [内核仅核对服务身份具写权限 \ #small[编译产物越权覆写系统计费日志]],
    bg: white, c: orange_s)

  line((6.35, 3.1), (6.35, 2.3), stroke: 0.85pt + orange_s, mark: arrow(orange_s))

  // 右栏：Capability 显式持证消除越权
  rect((8.9, 0.0), (17.2, 5.3), radius: 0.16, fill: green_f.lighten(55%), stroke: 0.85pt + green_s)
  content((13.05, 4.85), anchor: "center", text(fill: green_s)[按行 Capability 显式持证免疫])

  boxnode(draw, (9.3, 3.1), (12.3, 4.4),
    [调用者凭证表 \ #small[仅持自有句柄]],
    bg: white, c: grey_s)

  boxnode(draw, (13.7, 3.1), (16.8, 4.4),
    [能力编译服务 \ #small[隔离记账句柄]],
    bg: green_f, c: green_s)

  line((12.3, 3.75), (13.7, 3.75), stroke: 0.85pt + green_s, mark: arrow(green_s))
  content((13.0, 4.15), anchor: "center", small(text(fill: green_s)[传 `out_cap`]))

  boxnode(draw, (9.3, 0.4), (16.8, 2.3),
    [客体指认与授权绑定同一句柄 \ #small[仅写入 `out_cap`，账单不被挪用]],
    bg: white, c: green_s)

  line((15.25, 3.1), (15.25, 2.3), stroke: 0.85pt + green_s, mark: arrow(green_s))
})
