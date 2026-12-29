#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 3.6), (17.0, 6.7), radius: 0.12, fill: panel, stroke: 0.8pt + purple)
  content((8.5, 6.22), anchor: "center", small(text(fill: purple)[服务端发送事件 SSE：大语言模型逐词元单向流式响应]))

  boxnode(draw, (0.4, 4.0), (3.8, 5.7),
    [客户端界面\ 增量解码渲染],
    fillc: white, strokec: ink)

  boxnode(draw, (6.0, 4.0), (10.8, 5.7),
    [原生 HTTP 长响应\ `text/event-stream`],
    fillc: purple.lighten(92%), strokec: purple)

  boxnode(draw, (13.0, 4.0), (16.6, 5.7),
    [异步 ASGI 网关\ 大模型推理池],
    fillc: accent.lighten(90%), strokec: accent)

  line((3.8, 5.2), (6.0, 5.2), stroke: 0.8pt + ink, mark: arrow(ink))
  content((4.9, 5.55), anchor: "center", small[发提示词])

  line((6.0, 4.45), (3.8, 4.45), stroke: 0.85pt + purple, mark: arrow(purple))
  content((4.9, 4.08), anchor: "center", small(text(fill: purple)[词元事件流]))

  line((13.0, 4.85), (10.8, 4.85), stroke: 0.85pt + purple, mark: arrow(purple))
  content((11.9, 5.22), anchor: "center", small(text(fill: purple)[双换行块]))

  rect((0.0, 0.0), (17.0, 3.1), radius: 0.12, fill: panel, stroke: 0.8pt + accent)
  content((8.5, 2.62), anchor: "center", small(text(fill: accent)[WebSocket 协议升级：协同编辑与实时对战全双工双向帧通道]))

  boxnode(draw, (0.4, 0.4), (3.8, 2.1),
    [客户端应用\ 随时主动发帧],
    fillc: white, strokec: ink)

  boxnode(draw, (6.0, 0.4), (10.8, 2.1),
    [101 握手升级连接\ 双向轻量二进制帧],
    fillc: accent.lighten(90%), strokec: accent)

  boxnode(draw, (13.0, 0.4), (16.6, 2.1),
    [常驻实时服务\ 随时主动推帧],
    fillc: okcol.lighten(90%), strokec: okcol)

  line((3.8, 1.55), (6.0, 1.55), stroke: 0.8pt + accent, mark: arrow(accent))
  line((6.0, 0.95), (3.8, 0.95), stroke: 0.8pt + okcol, mark: arrow(okcol))
  line((10.8, 1.55), (13.0, 1.55), stroke: 0.8pt + accent, mark: arrow(accent))
  line((13.0, 0.95), (10.8, 0.95), stroke: 0.8pt + okcol, mark: arrow(okcol))
})
