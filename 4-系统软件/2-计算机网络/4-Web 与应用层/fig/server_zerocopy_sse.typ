// 4.2.4 Web 服务器 sendfile 静态零拷贝通路与动态应用池及 SSE 流式推送架构图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 左栏 传统 read/write 对比 sendfile 零拷贝通路 (0 .. 6.96)
  rect((0, 0.10), (6.96, 5.95), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.48, 5.66), anchor: "center", [*静态文件服务内核零拷贝（Zero-Copy）通路*])

  // 上半部 传统 read + write (4 次切换 + 2 次 CPU 拷贝)
  rect((0.20, 3.16), (6.76, 5.34), radius: 0.08, fill: white, stroke: 0.65pt + warn)
  content((3.48, 5.10), anchor: "center", tiny(text(fill: warn)[*传统 `read + write`（4 次态切换，2 次冗余 CPU 拷贝）*]))

  unit(draw, (0.36, 4.24), (1.96, 4.82), tiny[磁盘文件], bg: grey, c: ink)
  unit(draw, (2.36, 4.24), (4.22, 4.82), tiny[内核页缓存], new: true)
  unit(draw, (4.86, 4.24), (6.60, 4.82), tiny[用户态缓冲], bg: warn.lighten(90%), c: warn)
  unit(draw, (2.36, 3.30), (4.22, 3.88), tiny[套接字缓冲], new: true)
  unit(draw, (4.86, 3.30), (6.60, 3.88), tiny[网卡发包], bg: grey, c: ink)

  line((1.96, 4.53), (2.36, 4.53), stroke: 0.75pt + ink, mark: arrow(ink))
  line((4.22, 4.53), (4.86, 4.53), stroke: 0.8pt + warn, mark: arrow(warn))
  content((4.54, 4.74), anchor: "center", tiny(text(fill: warn)[CPU]))
  line((5.73, 4.24), (4.22, 3.72), stroke: 0.8pt + warn, mark: arrow(warn))
  content((5.58, 4.04), anchor: "west", tiny(text(fill: warn)[CPU]))
  line((4.22, 3.56), (4.86, 3.56), stroke: 0.75pt + ink, mark: arrow(ink))

  // 下半部 sendfile + SG-DMA 零拷贝
  rect((0.20, 0.30), (6.76, 2.94), radius: 0.08, fill: white, stroke: 0.75pt + okcol)
  content((3.48, 2.68), anchor: "center", tiny(text(fill: okcol)[*`sendfile` + 分散聚集 DMA（2 次态切换，0 次 CPU 拷贝）*]))

  unit(draw, (0.36, 1.48), (2.06, 2.30), tiny[磁盘文件\ 块设备], bg: grey, c: ink)
  unit(draw, (2.52, 1.48), (4.52, 2.30), tiny[*内核页缓存*\ Page Cache], new: true, w: 0.9pt)
  unit(draw, (4.98, 1.48), (6.60, 2.30), tiny[*网卡硬件*\ SG-DMA 直读], bg: okcol.lighten(88%), c: okcol)

  line((2.06, 1.89), (2.52, 1.89), stroke: 0.8pt + accent, mark: arrow(accent))
  content((2.29, 2.42), anchor: "center", tiny[DMA])
  line((4.52, 1.89), (4.98, 1.89), stroke: 0.9pt + okcol, mark: arrow(okcol))
  content((4.75, 2.42), anchor: "center", tiny(text(fill: okcol)[DMA]))

  unit(draw, (0.36, 0.46), (6.60, 1.24),
    tiny[单次 `sendfile` 调用仅向套接字缓冲追加页描述符\ 数据全程不进用户态内存，轻松跑满数十 Gb/s 静态带宽],
    bg: okcol.lighten(92%), c: okcol)

  // 右栏 动态网关进程池与 WebSocket / SSE 流式推送 (7.20 .. 14.18)
  rect((7.20, 0.10), (W, 5.95), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.69, 5.66), anchor: "center", [*动态网关进程池与实时流式推送机制*])

  // 动态进程池对比 CGI
  unit(draw, (7.40, 4.18), (9.42, 5.34),
    tiny[*前端 Web 网关*\ Nginx / Envoy\ 收拢公网连接],
    new: true)

  unit(draw, (10.48, 4.18), (13.98, 5.34),
    tiny[*常驻工作进程与协程池*\ FastCGI / WSGI / 异步 ASGI\ 免除 CGI 每请求 `fork` 开销],
    bg: okcol.lighten(90%), c: okcol)

  line((9.42, 4.76), (10.48, 4.76), stroke: 0.85pt + accent, mark: arrow(accent))
  content((9.95, 5.02), anchor: "center", tiny[本地通道])

  // SSE 流式推送（重点突出大模型逐 Token 流式输出）
  unit(draw, (7.40, 1.88), (13.98, 3.92),
    tiny[*服务端发送事件（SSE，`text/event-stream` 单向流）*\
      保持 HTTP 长响应，增量冲刷双换行块 `data: ...\n\n`\
      兼容 HTTP/2 复用、代理网关与 `Last-Event-ID` 续传\
      *大语言模型在线对话逐词元（Token）流式输出工业标准*\
      `Prompt` $->$ `data: {"tok":"智"}` $->$ `data: [DONE]`],
    bg: purple.lighten(93%), c: purple, w: 0.9pt)

  // WebSocket 双向全双工对比
  unit(draw, (7.40, 0.30), (13.98, 1.66),
    tiny[*WebSocket 协议升级（全双工双向帧通道）*\
      借 `101 Switching Protocols` 握手升级底层连接\
      收发双方随时独立推送轻量帧，契合协同编辑与对战],
    bg: white, c: accent)
})
