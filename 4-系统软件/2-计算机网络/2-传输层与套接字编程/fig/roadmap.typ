// 4.2.2 传输层与套接字编程开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*不可靠网络层之上端到端传输的核心矛盾与设计追问*\
      #small[如何将主机级无状态分组转发扩展为进程间可靠字节流，兼顾接收缓冲安全、共享链路公平与编程清晰]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、复用与可靠原理], [*滑动窗口与自适应超时*],
      [端口五元组解复用 \ 序列号确认与校验和 \ 选择重传与 RTO 估算]),
    (1 * (bw + gap), [二、TCP 连接状态机], [*握手挥手与游荡消亡*],
      [随机初始序列号防伪 \ 三次握手与半连接池 \ 四次挥手与 2MSL 等待]),
    (2 * (bw + gap), [三、流控与拥塞控制], [*双窗口闭环与带宽积*],
      [接收窗口防缓冲溢出 \ 慢启动与 AIMD 锯齿 \ 缓冲膨胀与 BBR 建模]),
    (3 * (bw + gap), [四、套接字流式编程], [*生命周期与长度分帧*],
      [监听队列与已连接句柄 \ 无边界字节流拆包合并 \ 长度前缀与禁用 Nagle]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([会话\ 边界], [速率\ 治理], [系统\ 契约])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[衔接高并发服务模型])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*承接网络层尽力交付与文件描述符，支撑并发服务器、Web 协议与远程调用*\
      #small[承接第 4.1 节进程描述符与第 4.2.1 节 IP 转发，服务第 4.2.3 节异步多路复用、第 4.2.4 节 HTTP 与第 4.3.1 节 RPC]],
    new: false, w: 0.85pt)
})
