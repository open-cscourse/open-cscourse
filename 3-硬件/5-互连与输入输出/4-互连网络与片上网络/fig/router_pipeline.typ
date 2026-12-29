// 3.5.4 片上虚通道路由器五级流水微结构与前瞻投机压缩
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上半部：路由器内部数据通路与仲裁器
  rect((0, 2.45), (17.4, 6.30), radius: 0.14, fill: grey.lighten(65%), stroke: 0.7pt + ink.lighten(40%))
  content((8.7, 5.92), anchor: "center", small[五端口片上虚通道路由器数据通路与控制微结构])

  line((0.35, 4.52), (1.35, 4.52), stroke: 1.1pt + ink, mark: arrow(ink))
  content((0.82, 4.98), anchor: "center", tiny[物理入线])

  boxnode(draw, (1.40, 4.92), (4.65, 5.54), tiny[VC0 请求类缓冲], bg: accent.lighten(88%), c: accent)
  boxnode(draw, (1.40, 4.21), (4.65, 4.83), tiny[VC1 窥探类缓冲], bg: accent.lighten(88%), c: accent)
  boxnode(draw, (1.40, 3.50), (4.65, 4.12), tiny[VC2 响应类缓冲], bg: okcol.lighten(88%), c: okcol)

  boxnode(draw, (1.40, 2.68), (11.35, 3.32),
    tiny[路由计算 RC  |  虚通道分配器 VA  |  交叉开关仲裁器 SA],
    bg: gold.lighten(88%), c: gold)

  boxnode(draw, (5.85, 3.56), (11.55, 5.50),
    tiny[5×5 多路选择器交叉开关\ 东/西/南/北/本地核五端口\ ST 开关穿越],
    bg: white, c: accent)

  line((4.68, 5.23), (5.82, 5.05), stroke: 0.85pt + accent, mark: arrow(accent))
  line((4.68, 4.52), (5.82, 4.52), stroke: 0.85pt + accent, mark: arrow(accent))
  line((4.68, 3.81), (5.82, 3.99), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((8.70, 3.34), (8.70, 3.54), stroke: 0.85pt + gold, mark: arrow(gold))

  boxnode(draw, (12.75, 4.62), (16.95, 5.50), tiny[东向出线（LT 链路穿越）], bg: white, c: ink)
  boxnode(draw, (12.75, 3.56), (16.95, 4.44), tiny[北向出线（LT 链路穿越）], bg: white, c: ink)
  line((11.58, 5.06), (12.72, 5.06), stroke: 0.95pt + accent, mark: arrow(accent))
  line((11.58, 4.00), (12.72, 4.00), stroke: 0.95pt + okcol, mark: arrow(okcol))

  line((16.95, 3.00), (11.40, 3.00), stroke: (paint: okcol, thickness: 0.9pt, dash: "dashed"), mark: arrow(okcol))
  content((14.20, 3.28), anchor: "center", tiny(text(fill: okcol)[反向回传信用信号]))

  // 下半部：经典五级流水与前瞻投机二拍压缩
  rect((0, 0), (17.4, 2.22), radius: 0.14, fill: accent.lighten(95%), stroke: 0.7pt + accent.lighten(30%))

  content((1.65, 1.60), anchor: "center", tiny[经典五级流水])
  let stg = ("RC 路由", "VA 虚道", "SA 仲裁", "ST 开关", "LT 走线")
  for i in range(5) {
    let sx = 3.25 + i * 2.75
    boxnode(draw, (sx, 1.28), (sx + 2.35, 1.92), tiny[#stg.at(i)],
      bg: if i < 2 { bad.lighten(90%) } else { white },
      c: if i < 2 { bad } else { accent })
    if i < 4 {
      line((sx + 2.37, 1.60), (sx + 2.73, 1.60), stroke: 0.8pt + ink, mark: arrow(ink))
    }
  }

  content((1.65, 0.62), anchor: "center", tiny(text(fill: okcol)[压缩二拍过站]))
  boxnode(draw, (3.25, 0.28), (5.60, 0.96), tiny[上一跳预做 NRC], bg: okcol.lighten(90%), c: okcol)
  boxnode(draw, (6.00, 0.28), (11.10, 0.96), tiny[VA 与投机 SA 同拍并行], bg: okcol.lighten(88%), c: okcol)
  boxnode(draw, (11.50, 0.28), (13.85, 0.96), tiny[ST 开关], bg: white, c: okcol)
  boxnode(draw, (14.25, 0.28), (16.60, 0.96), tiny[LT 走线], bg: white, c: okcol)
  line((11.12, 0.62), (11.48, 0.62), stroke: 0.8pt + okcol, mark: arrow(okcol))
  line((13.87, 0.62), (14.23, 0.62), stroke: 0.8pt + okcol, mark: arrow(okcol))
})
