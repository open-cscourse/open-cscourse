// 4.2.2 POSIX 套接字系统调用生命周期、字节流分帧与 Nagle 延迟陷阱图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 左栏 套接字描述符生命周期 (0 .. 6.55)
  rect((0, 0.10), (6.55, 5.85), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.27, 5.55), anchor: "center", [*POSIX 套接字生命周期与双句柄分工*])

  content((1.68, 5.12), anchor: "center", tiny[*服务端进程*])
  content((5.05, 5.12), anchor: "center", tiny[*客户端进程*])

  unit(draw, (0.20, 4.38), (3.16, 4.94), tiny[`socket()` -> `bind()`\ 绑定本地地址与端口], new: true)
  line((1.68, 4.38), (1.68, 4.08), stroke: 0.8pt + ink, mark: arrow(ink))
  unit(draw, (0.20, 3.46), (3.16, 4.06), tiny[`listen(lfd, n)`\ 监听句柄 `lfd` 专职迎客], new: true)
  line((1.68, 3.46), (1.68, 3.14), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (3.72, 3.34), (6.36, 4.38), tiny[`socket()`\ `connect(addr)`\ 触发三次握手], bg: white, c: accent)
  line((3.72, 3.80), (3.16, 3.76), stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"), mark: arrow(accent))

  unit(draw, (0.20, 2.42), (3.16, 3.12), tiny[`cfd = accept(lfd)`\ 返回专属连接句柄 `cfd`], bg: okcol.lighten(88%), c: okcol)
  line((1.68, 2.42), (1.68, 2.10), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (0.20, 1.38), (3.16, 2.08), tiny[`recv` / `send(cfd)`\ 读写内核套接字缓冲], bg: white, c: ink)
  unit(draw, (3.72, 1.38), (6.36, 2.08), tiny[`send` / `recv(fd)`\ 全双工字节流收发], bg: white, c: ink)
  line((3.16, 1.73), (3.72, 1.73), stroke: 0.8pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.68))

  unit(draw, (0.20, 0.26), (6.36, 1.18),
    tiny[`shutdown(SHUT_WR)` 直接发 `FIN` 执行优雅半关闭\
      区别于仅递减文件描述符引用计数的 `close()`],
    bg: warn.lighten(92%), c: warn)

  // 右栏 字节流无边界拆包合并、长度前缀分帧与 Nagle 互锁 (6.82 .. 14.18)
  rect((6.82, 0.10), (W, 5.85), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.50, 5.55), anchor: "center", [*无边界字节流拆包合并与定长前缀分帧*])

  content((10.50, 5.10), anchor: "center", tiny[发送端连续调用 `send(MsgA)` 与 `send(MsgB)` 注入字节流])
  unit(draw, (7.05, 4.38), (10.15, 4.90), tiny[应用消息 A (`300 B`)], new: true)
  unit(draw, (10.25, 4.38), (13.95, 4.90), tiny[应用消息 B (`500 B`)], bg: purple.lighten(90%), c: purple)

  line((10.50, 4.38), (10.50, 4.00), stroke: 0.8pt + warn, mark: arrow(warn))
  content((10.65, 4.19), anchor: "west", tiny(text(fill: warn)[内核按 `MSS`/窗口任意合并切分]))

  unit(draw, (7.05, 3.38), (11.65, 3.96), tiny[`recv` 首读 `A(300B)+B头(140B)`], bg: warn.lighten(90%), c: warn)
  unit(draw, (11.75, 3.38), (13.95, 3.96), tiny[`recv` 次读 `B尾`], bg: warn.lighten(90%), c: warn)

  // 长度前缀分帧格式
  content((10.50, 3.06), anchor: "center", tiny[*应用层长度前缀分帧（Length-Prefixed Framing）与循环读取*])
  unit(draw, (7.05, 2.26), (9.30, 2.86), tiny[`4 B` 大端长度头\ `len = N`], bg: okcol.lighten(88%), c: okcol)
  unit(draw, (9.30, 2.26), (13.95, 2.86), tiny[`N B` 变长消息有效载荷\ 先读满 `4 B` 再循环读满 `N B`], bg: white, c: okcol)

  // Nagle + Delayed ACK 尾延迟陷阱框
  unit(draw, (7.05, 0.26), (13.95, 2.04),
    tiny[*Nagle 攒小包叠加延迟确认（Delayed ACK）尾延迟陷阱*\
      分两次 `send` 先写短帧头再写短帧体时，对端延迟确认苦等\
      第 2 段才回 `ACK`，本端 Nagle 因首段未确认扣住第 2 段不发\
      *调优策略* 合包单次写入，设 `TCP_NODELAY` 禁 Nagle],
    bg: warn.lighten(92%), c: warn)
})
