// 模块化强制隔离边界与端到端原则在分层系统中的职责权衡。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：模块化边界强度与跨界性能税
  content((4.3, 7.35), anchor: "center", [*模块化隔离边界与跨界开销*])

  box_node(draw, (0.3, 4.95), (8.3, 6.75),
    [*软模块化（同进程函数）*\ #small[1–3 ns；野指针可污染全进程]],
    fill_c: soft, stroke_c: ink)

  box_node(draw, (0.3, 2.65), (8.3, 4.45),
    [*硬件强隔离（MMU 独立进程）*\ #small[百纳秒；页表阻断越界访存]],
    fill_c: accent.lighten(90%), stroke_c: accent)

  box_node(draw, (0.3, 0.35), (8.3, 2.15),
    [*跨机强隔离（网络 RPC）*\ #small[微秒至毫秒；隔离单机崩溃]],
    fill_c: white, stroke_c: accent, w: 0.95pt)

  // 右栏：分层系统中的端到端职责划分
  content((13.2, 7.35), anchor: "center", [*分层系统中的端到端职责*])

  box_node(draw, (9.1, 5.25), (11.7, 6.75), [*发送端*], fill_c: white, stroke_c: ink)
  box_node(draw, (14.7, 5.25), (17.3, 6.75), [*接收端*], fill_c: white, stroke_c: ink)
  line((11.7, 6.0), (14.7, 6.0), stroke: 1.1pt + accent, mark: darr(accent))

  box_node(draw, (9.1, 3.0), (17.3, 4.75),
    [*应用端点兜底最终正确性*\ #small[落盘后核对 SHA-256 摘要]],
    fill_c: accent.lighten(88%), stroke_c: accent, w: 1.0pt)

  box_node(draw, (9.1, 0.35), (17.3, 2.25),
    [*底层链路仅做轻量路径优化*\ #small[逐跳校验降重传率，保持核心极简]],
    fill_c: soft, stroke_c: ink)

  line((10.4, 5.25), (10.4, 4.75), stroke: 0.85pt + accent)
  line((16.0, 5.25), (16.0, 4.75), stroke: 0.85pt + accent)
  line((13.2, 3.0), (13.2, 2.25), stroke: (paint: line_grey, thickness: 0.85pt, dash: "dashed"))
})
