// 分组交换单跳四维延迟分解、流量强度发散曲线与互联网 IP 细腰沙漏模型图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 左栏：单跳四维延迟分解与排队延迟非线性发散
  rect((0, 0.10), (7.05, 6.20), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(60%))
  content((3.52, 5.86), anchor: "center", [*分组交换单跳四维延迟与排队发散*])

  unit(draw, (0.25, 4.35), (2.78, 5.48),
    tiny[*路由器缓冲队列*\ 查表处理 $d_"proc"$\ 排队等待 $d_"queue"$],
    new: true, w: 0.8pt)

  unit(draw, (4.58, 4.35), (6.82, 5.48),
    tiny[*下一跳接收接口*\ 带宽延迟积\ $"BDP" = R times "RTT"$],
    bg: white, c: ink, w: 0.78pt)

  line((2.81, 5.05), (4.55, 5.05), stroke: 1.1pt + accent, mark: arrow(accent))
  content((3.68, 5.32), anchor: "center", tiny(text(fill: accent)[传输 $d_"trans" = L / R$]))
  content((3.68, 4.66), anchor: "center", tiny[传播 $d_"prop" = d / c$])

  // 流量强度曲线坐标框
  rect((0.30, 0.32), (6.78, 4.05), radius: 0.08, fill: white, stroke: 0.7pt + ink.lighten(30%))
  content((3.54, 3.76), anchor: "center", tiny[*平均排队延迟随流量强度 $rho = L a / R$ 的非线性发散*])

  line((1.15, 0.95), (6.25, 0.95), stroke: 0.75pt + ink, mark: arrow(ink))
  line((1.15, 0.95), (1.15, 3.42), stroke: 0.75pt + ink, mark: arrow(ink))
  content((3.75, 0.56), anchor: "center", tiny[流量强度 $rho = L a / R$])
  content((0.72, 2.25), anchor: "center", tiny[$d_"queue"$])

  line((5.65, 0.95), (5.65, 3.35), stroke: (paint: warn, thickness: 0.75pt, dash: "dashed"))
  content((5.65, 0.76), anchor: "center", tiny(text(fill: warn)[$1.0$]))
  content((1.15, 0.76), anchor: "center", tiny[$0$])
  content((3.40, 0.76), anchor: "center", tiny[$0.5$])

  bezier((1.20, 1.00), (4.30, 1.38), (2.60, 1.02), (3.65, 1.14), stroke: 1.15pt + accent)
  bezier((4.30, 1.38), (5.48, 3.30), (4.95, 1.66), (5.35, 2.35), stroke: 1.15pt + warn)

  content((2.65, 1.65), anchor: "center", tiny[统计复用平稳区\ $rho < 0.7$ 排队极短])
  content((4.12, 2.82), anchor: "center", tiny(text(fill: warn)[$rho -> 1$ 队列激增\ 缓冲满触发丢包]))

  // 右栏：协议分层封装与 IP 细腰沙漏模型
  rect((7.30, 0.10), (W, 6.20), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((10.75, 5.86), anchor: "center", text(fill: accent)[*互联网 IP 细腰沙漏栈与逐层封装*])

  unit(draw, (7.58, 4.72), (13.92, 5.48),
    tiny[*应用层（4.2.4）* HTTP、DNS、gRPC 消息],
    bg: white, c: ink, w: 0.78pt)

  unit(draw, (8.12, 3.82), (13.38, 4.54),
    tiny[*传输层（4.2.2）* TCP、UDP、QUIC 端到端传输],
    bg: white, c: ink, w: 0.78pt)

  unit(draw, (8.68, 2.74), (12.82, 3.64),
    tiny[*网络层窄腰（4.2.1）*\ *IPv4 与 IPv6 全局尽力转发*],
    bg: warn.lighten(91%), c: warn, w: 0.95pt)

  unit(draw, (8.12, 1.86), (13.38, 2.58),
    tiny[*链路层（4.2.1）* 以太网、Wi-Fi、RoCEv2 帧],
    new: true, w: 0.8pt)

  unit(draw, (7.58, 0.98), (13.92, 1.70),
    tiny[*物理层* 双绞线铜缆、光纤链路、无线电磁波],
    bg: white, c: ink, w: 0.78pt)

  line((7.58, 4.72), (8.68, 3.64), stroke: (paint: accent, thickness: 0.7pt, dash: "dashed"))
  line((13.92, 4.72), (12.82, 3.64), stroke: (paint: accent, thickness: 0.7pt, dash: "dashed"))
  line((8.68, 2.74), (7.58, 1.70), stroke: (paint: accent, thickness: 0.7pt, dash: "dashed"))
  line((12.82, 2.74), (13.92, 1.70), stroke: (paint: accent, thickness: 0.7pt, dash: "dashed"))

  unit(draw, (7.58, 0.26), (9.05, 0.78), tiny[*以太网头*], new: true, w: 0.7pt)
  unit(draw, (9.05, 0.26), (10.22, 0.78), tiny[*IP 头*], bg: warn.lighten(91%), c: warn, w: 0.7pt)
  unit(draw, (10.22, 0.26), (11.42, 0.78), tiny[*TCP 头*], bg: white, c: ink, w: 0.7pt)
  unit(draw, (11.42, 0.26), (12.82, 0.78), tiny[*应用载荷*], bg: grey.lighten(30%), c: ink, w: 0.7pt)
  unit(draw, (12.82, 0.26), (13.92, 0.78), tiny[*CRC*], new: true, w: 0.7pt)
})
