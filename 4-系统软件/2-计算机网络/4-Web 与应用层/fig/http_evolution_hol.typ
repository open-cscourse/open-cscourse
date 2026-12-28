// 4.2.4 HTTP 四代演进与跨层队头阻塞（HoL Blocking）消解机制对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 第一栏 HTTP/1.0 与 HTTP/1.1 应用层队头阻塞 (0 .. 4.46)
  rect((0, 0.10), (4.46, 5.95), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((2.23, 5.66), anchor: "center", [*HTTP/1.x 串行阻塞*])

  unit(draw, (0.20, 4.30), (4.26, 5.32),
    tiny[*HTTP/1.0 短连接*\ 每取一件资源重走三次握手\ 频繁耗费建连往返与慢启动],
    bg: white, c: ink)

  unit(draw, (0.20, 1.92), (4.26, 4.10),
    tiny[*HTTP/1.1 持久连接*\ 复用单条 TCP 传多笔请求\ 纯文本无流号须严格按序响应\ *慢响应大文件堵死后续请求*],
    bg: warn.lighten(90%), c: warn)

  // 串行队列示意条
  unit(draw, (0.22, 1.12), (2.28, 1.72), tiny[响应 1 耗时漫长], bg: warn.lighten(82%), c: warn)
  unit(draw, (2.32, 1.12), (3.26, 1.72), tiny[等 2], bg: white, c: warn)
  unit(draw, (3.30, 1.12), (4.24, 1.72), tiny[等 3], bg: white, c: warn)

  content((2.23, 0.58), anchor: "center",
    tiny(text(fill: warn)[*应用层队头阻塞*\ 浏览器被迫开 6 条连接缓解]))

  // 第二栏 HTTP/2 二进制分帧与 TCP 传输层队头阻塞 (4.68 .. 9.30)
  rect((4.68, 0.10), (9.30, 5.95), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((6.99, 5.66), anchor: "center", [*HTTP/2 帧复用与 TCP 阻塞*])

  unit(draw, (4.88, 4.12), (9.10, 5.32),
    tiny[*二进制分帧与 HPACK 压缩*\ 单连接内交错复用多条 `Stream`\ 消除应用层串行等待与首部冗余],
    new: true)

  // 单条 TCP 管道内的帧与丢包冻结
  content((6.99, 3.84), anchor: "center", tiny[共享单一内核 TCP 字节流管道])
  unit(draw, (4.88, 3.04), (5.88, 3.64), tiny[流 1 丢], bg: warn.lighten(82%), c: warn)
  unit(draw, (5.94, 3.04), (6.94, 3.64), tiny[流 2 达], new: true)
  unit(draw, (7.00, 3.04), (8.00, 3.64), tiny[流 3 达], bg: purple.lighten(90%), c: purple)
  unit(draw, (8.06, 3.04), (9.10, 3.64), tiny[流 2 达], new: true)

  unit(draw, (4.88, 1.12), (9.10, 2.82),
    tiny[*内核按序交付引发跨流冻结*\ 内核 TCP 不识上层独立流边界\ 流 1 单个报文段丢失等待重传期\ 流 2 与流 3 已达字节全被扣留],
    bg: warn.lighten(92%), c: warn)

  content((6.99, 0.58), anchor: "center",
    tiny(text(fill: warn)[*传输层队头阻塞*\ 弱网丢包下吞吐显著退化]))

  // 第三栏 HTTP/3 与用户态 QUIC 流间丢包隔离 (9.52 .. 14.18)
  rect((9.52, 0.10), (W, 5.95), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((11.85, 5.66), anchor: "center", [*HTTP/3 与 QUIC 独立流*])

  unit(draw, (9.72, 4.12), (13.98, 5.32),
    tiny[*UDP 之上融合 TLS 1.3 握手*\ 传输协商与密钥交换一步完成\ 首连仅 `1-RTT`，会话恢复 `0-RTT`],
    bg: okcol.lighten(90%), c: okcol)

  // 三条各自独立的流缓冲区
  content((11.85, 3.84), anchor: "center", tiny[用户态按流独立维护重传与按序缓冲])
  unit(draw, (9.72, 3.16), (13.98, 3.64), tiny[流 1 丢包 $->$ 仅流 1 等待重传补齐], bg: warn.lighten(90%), c: warn)
  unit(draw, (9.72, 2.58), (13.98, 3.06), tiny[流 2 完好 $->$ 即刻向上层交付渲染], bg: okcol.lighten(88%), c: okcol)
  unit(draw, (9.72, 2.00), (13.98, 2.48), tiny[流 3 完好 $->$ 即刻向上层交付渲染], bg: okcol.lighten(88%), c: okcol)

  unit(draw, (9.72, 1.02), (13.98, 1.84),
    tiny[*Connection ID 连接迁移*\ 脱离五元组绑定，切网免重握手],
    bg: purple.lighten(92%), c: purple)

  content((11.85, 0.58), anchor: "center",
    tiny(text(fill: okcol)[*根除传输层队头阻塞*\ 移动弱网与切网保持低尾延迟]))
})
