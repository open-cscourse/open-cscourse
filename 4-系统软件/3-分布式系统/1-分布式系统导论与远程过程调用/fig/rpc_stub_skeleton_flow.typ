#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  boxnode(draw, (5.5, 6.0), (12.1, 7.2),
    small[接口定义语言契约（`.proto`）\ `service Account { Deduct }`],
    bg: accent.lighten(92%), c: accent)

  line((5.5, 6.5), (3.1, 5.5), stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"), mark: arrow(accent))
  content((3.6, 6.3), anchor: "center", tiny(text(fill: accent)[生成存根]))

  line((12.1, 6.5), (14.5, 5.5), stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"), mark: arrow(accent))
  content((14.0, 6.3), anchor: "center", tiny(text(fill: accent)[生成骨架]))

  rect((0.2, 0.2), (6.0, 5.5), radius: 0.14, fill: panel, stroke: 0.7pt + border)
  content((3.1, 5.1), anchor: "center", [客户端进程])

  boxnode(draw, (0.6, 3.7), (5.6, 4.7), small[业务调用 `stub.deduct(req)`], bg: white, c: ink)
  line((3.1, 3.7), (3.1, 3.2), stroke: 0.8pt + accent, mark: arrow(accent))

  boxnode(draw, (0.6, 2.0), (5.6, 3.2),
    small[客户端存根 Client Stub\ 参数序列化编组与时限注入],
    bg: accent.lighten(92%), c: accent)
  line((3.1, 2.0), (3.1, 1.5), stroke: 0.8pt + accent, mark: arrow(accent))

  boxnode(draw, (0.6, 0.4), (5.6, 1.5),
    small[传输运行时 长度前缀分帧],
    bg: okcol.lighten(91%), c: okcol)

  rect((11.6, 0.2), (17.4, 5.5), radius: 0.14, fill: panel, stroke: 0.7pt + border)
  content((14.5, 5.1), anchor: "center", [服务端进程])

  boxnode(draw, (12.0, 3.7), (17.0, 4.7), small[业务实现 `Account.deduct`], bg: white, c: ink)
  line((14.5, 3.2), (14.5, 3.7), stroke: 0.8pt + accent, mark: arrow(accent))

  boxnode(draw, (12.0, 2.0), (17.0, 3.2),
    small[服务端骨架 Server Skeleton\ 方法路由与反序列化解包],
    bg: accent.lighten(92%), c: accent)
  line((14.5, 1.5), (14.5, 2.0), stroke: 0.8pt + accent, mark: arrow(accent))

  boxnode(draw, (12.0, 0.4), (17.0, 1.5),
    small[传输运行时 字节流拆帧写回],
    bg: okcol.lighten(91%), c: okcol)

  line((5.6, 1.15), (12.0, 1.15), stroke: 0.9pt + accent, mark: arrow(accent))
  content((8.8, 1.55), anchor: "center", tiny(text(fill: accent)[请求帧 `[长度 | ID | TLV]`]))

  line((12.0, 0.70), (5.6, 0.70), stroke: (paint: okcol, thickness: 0.9pt, dash: "dashed"), mark: arrow(okcol))
  content((8.8, 0.30), anchor: "center", tiny(text(fill: okcol)[响应帧 `[长度 | ID | 结果]`]))
})
