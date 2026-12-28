// 3.5.4 虚通道路由器微结构五级流水线与消除队头阻塞原理图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏外框 (0 .. 7.10)
  rect((0, 0), (7.10, 6.05), radius: 0.12, fill: grey.lighten(60%), stroke: 0.7pt + ink.lighten(40%))
  content((3.55, 5.78), anchor: "center", small[*虚通道（VC）路由器微结构与五级压缩流水线*])

  // 路由器内部框图
  rect((0.18, 2.22), (6.92, 5.48), radius: 0.10, fill: white, stroke: 0.7pt + accent.lighten(25%))
  content((3.55, 5.26), anchor: "center", tiny(text(fill: accent)[*单物理输入端口多虚通道队列与控制加数据通路*]))

  // 输入多虚通道
  unit(draw, (0.94, 4.38), (2.74, 4.96), tiny[*`VC0`* 请求类队列], new: true)
  unit(draw, (0.94, 3.68), (2.74, 4.26), tiny[*`VC1`* 转发类队列], new: true)
  unit(draw, (0.94, 2.98), (2.74, 3.56), tiny[*`VC2`* 响应类队列], bg: okcol.lighten(90%), c: okcol)
  line((0.26, 3.97), (0.90, 3.97), stroke: 1.0pt + ink, mark: arrow(ink))
  content((0.56, 4.56), anchor: "center", tiny[物理\ 入线])

  // 控制单元 RC + VA + SA
  unit(draw, (0.68, 2.34), (4.92, 2.86),
    tiny[*`RC`* 路由 | *`VA`* 虚道分配 | *`SA`* 开关仲裁],
    bg: gold.lighten(88%), c: gold)

  // 5x5 Crossbar
  unit(draw, (3.26, 3.12), (4.92, 4.86),
    tiny[*5x5 交叉*\ *开关矩阵*\ （东/西/南/\ 北/本地核）\ *`ST` 穿越*],
    bg: accent.lighten(86%), c: accent)

  line((2.76, 4.67), (3.24, 4.46), stroke: 0.75pt + accent, mark: arrow(accent))
  line((2.76, 3.97), (3.24, 3.97), stroke: 0.75pt + accent, mark: arrow(accent))
  line((2.76, 3.27), (3.24, 3.48), stroke: 0.75pt + okcol, mark: arrow(okcol))
  line((4.07, 2.88), (4.07, 3.10), stroke: 0.75pt + gold, mark: arrow(gold))

  // 输出端口与链路 LT
  unit(draw, (5.28, 4.10), (6.76, 4.86), tiny[*东向出线*\ *`LT`* 链路穿越], bg: white, c: ink)
  unit(draw, (5.28, 3.12), (6.76, 3.88), tiny[*北向出线*\ *`LT`* 链路穿越], bg: white, c: ink)
  line((4.94, 4.48), (5.26, 4.48), stroke: 0.85pt + accent, mark: arrow(accent))
  line((4.94, 3.50), (5.26, 3.50), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((6.02, 2.60), anchor: "center", tiny(text(fill: okcol)[反向回传信用线]))

  // 左下 五级经典流水 vs 前瞻+投机压缩流水
  rect((0.18, 0.16), (6.92, 2.08), radius: 0.10, fill: accent.lighten(96%), stroke: 0.7pt + accent.lighten(30%))
  content((3.55, 1.86), anchor: "center", tiny(text(fill: accent)[*路由器流水级划分与低延迟前瞻投机压缩*]))

  let stg = ("RC 路由", "VA 虚道", "SA 开关", "ST 穿越", "LT 走线")
  for i in range(5) {
    let sx = 0.32 + i * 1.30
    unit(draw, (sx, 1.16), (sx + 1.18, 1.64), tiny[*#stg.at(i)*],
      bg: if i < 2 { warn.lighten(90%) } else { white },
      c: if i < 2 { warn } else { accent })
    if i < 4 {
      line((sx + 1.18, 1.40), (sx + 1.30, 1.40), stroke: 0.7pt + ink)
    }
  }
  unit(draw, (0.32, 0.26), (6.76, 1.04),
    tiny[*前瞻路由（`NRC`）* 上一跳预计算下一跳方向，省去首拍 `RC`\ *投机仲裁（Speculative `SA`）* 与 `VA` 同拍并行，2 拍过站],
    bg: okcol.lighten(92%), c: okcol)

  // 右栏外框 (7.35 .. 14.20)
  rect((7.35, 0), (14.20, 6.05), radius: 0.12, fill: grey.lighten(60%), stroke: 0.7pt + ink.lighten(40%))
  content((10.77, 5.78), anchor: "center", small[*单队列队头阻塞（HoL）与多虚通道解耦机制*])

  // 右上 单 FIFO 队头阻塞
  rect((7.53, 3.22), (14.02, 5.48), radius: 0.10, fill: warn.lighten(95%), stroke: 0.7pt + warn.lighten(30%))
  content((10.77, 5.24), anchor: "center", tiny(text(fill: warn)[*1. 单 FIFO 队列遭遇队头阻塞（空闲输出端口被迫荒废）*]))

  unit(draw, (7.72, 4.02), (9.32, 4.78), tiny[*后包 `B`*\ 想去空闲北口], bg: okcol.lighten(88%), c: okcol)
  unit(draw, (9.40, 4.02), (11.00, 4.78), tiny(text(fill: warn)[*队头包 `A`*\ 卡在拥塞东口]), bg: warn.lighten(84%), c: warn)
  unit(draw, (11.75, 4.38), (13.84, 5.00), tiny(text(fill: warn)[*东口* 信用为 0]), bg: warn.lighten(88%), c: warn)
  unit(draw, (11.75, 3.44), (13.84, 4.12), tiny(text(fill: okcol)[*北口* 空闲却饥饿]), bg: white, c: okcol)

  line((11.02, 4.54), (11.73, 4.68), stroke: (paint: warn, thickness: 0.9pt, dash: "dashed"), mark: arrow(warn))
  content((9.88, 3.58), anchor: "center", tiny(text(fill: warn)[`B` 被 `A` 挡在同一 FIFO 后方无法越过]))

  // 右下 多虚通道分流与协议隔离
  rect((7.53, 0.16), (14.02, 3.06), radius: 0.10, fill: okcol.lighten(95%), stroke: 0.7pt + okcol.lighten(30%))
  content((10.77, 2.82), anchor: "center", tiny(text(fill: okcol)[*2. 多虚通道共享单条物理线（越过阻塞并隔离协议类）*]))

  unit(draw, (7.72, 1.94), (10.90, 2.54), tiny(text(fill: warn)[*`VC0`* 包 `A` 原地等东口信用]), bg: warn.lighten(90%), c: warn)
  unit(draw, (7.72, 1.18), (10.90, 1.78), tiny(text(fill: okcol)[*`VC1`* 包 `B` 赢 `SA` 直通北口]), bg: okcol.lighten(86%), c: okcol)

  unit(draw, (11.55, 1.94), (13.84, 2.54), tiny[*东口* 暂停发送], bg: white, c: warn)
  unit(draw, (11.55, 1.18), (13.84, 1.78), tiny(text(fill: okcol)[*北口* 满速发 `B`]), bg: okcol.lighten(88%), c: okcol)
  line((10.92, 1.48), (11.53, 1.48), stroke: 1.0pt + okcol, mark: arrow(okcol))

  unit(draw, (7.72, 0.28), (13.84, 1.04),
    tiny[*协议级隔离* 请求与响应分置独立虚通道类（`VN0`/`VN2`）\ 高类响应畅通排空，免被等待响应的低类请求反堵死锁],
    bg: white, c: accent)
})
