#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.0), (8.2, 6.5), radius: 0.14, fill: panel, stroke: 0.8pt + accent)
  content((4.1, 5.95), anchor: "center", [REST 面向资源文本接口])

  boxnode(draw, (0.5, 4.2), (7.7, 5.4),
    small[载荷编码：JSON 可读键值对文本],
    fillc: white, strokec: accent)

  boxnode(draw, (0.5, 2.6), (7.7, 3.8),
    small[传输承载：HTTP/1.1 或 HTTP/2],
    fillc: accent.lighten(92%), strokec: accent)

  boxnode(draw, (0.5, 0.45), (7.7, 2.2),
    small[适用场景：浏览器前端与开放公网接口\ 字段自描述易调试，文本解析开销较高],
    fillc: white, strokec: ink)

  rect((8.8, 0.0), (17.0, 6.5), radius: 0.14, fill: panel, stroke: 0.8pt + okcol)
  content((12.9, 5.95), anchor: "center", [gRPC 强模式远程过程调用])

  boxnode(draw, (9.3, 4.2), (16.5, 5.4),
    small[载荷编码：Protobuf 二进制紧凑编码],
    fillc: okcol.lighten(90%), strokec: okcol)

  boxnode(draw, (9.3, 2.6), (16.5, 3.8),
    small[传输承载：HTTP/2 多路复用双向流],
    fillc: okcol.lighten(90%), strokec: okcol)

  boxnode(draw, (9.3, 0.45), (16.5, 2.2),
    small[适用场景：数据中心跨语言微服务通信\ 强类型编译生成桩代码，高吞吐低延迟],
    fillc: white, strokec: okcol)
})
