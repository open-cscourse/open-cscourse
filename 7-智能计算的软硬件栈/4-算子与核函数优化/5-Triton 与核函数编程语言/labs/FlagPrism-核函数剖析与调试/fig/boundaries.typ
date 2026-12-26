// FlagPrism 在天数智芯 BI-V150 路径上的观测能力版图与工程边界汇总图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 左列：已验证可用能力
  rect((0, 0.60), (6.90, 5.75), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((3.45, 5.40), anchor: "center", text(fill: accent)[*当前路径可直接依赖的观测能力*])

  unit(draw, (0.30, 3.25), (6.60, 5.02),
    tiny[*Profiler 性能观测*\ 主机侧核函数发射耗时（支持直跑与重放对比）\ 核内 `tt.load` / `tt.store` 指令级读写字节分解\ 由 `launch_metadata` 注入理论 `bytes` 与 `flops32`],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (0.30, 0.88), (6.60, 2.98),
    tiny[*Debugger 核内排错*\ 逐语句 `nan` / `inf` / `zero` 计数与均值、极值、范数\ 二级全量 `.npy` 转储、位宽转换诊断与逐通道检索\ 一维可证连续指针链（如 `vector_add`）完整步长摘要],
    bg: white, c: accent, w: 0.75pt)

  // 右列：当前平台边界
  let dx = 7.30
  rect((dx, 0.60), (W, 5.75), radius: 0.12, stroke: 0.85pt + warn, fill: warn.lighten(96%))
  content((dx + 3.45, 5.40), anchor: "center", text(fill: warn)[*当前硬件与编译器路径的能力边界*])

  unit(draw, (dx + 0.30, 3.25), (dx + 6.60, 5.02),
    tiny[*Profiler 边界*\ 暂不导出卡内硬件时长、实测带宽与占用率\ `ixKN` 须由外部 CLI 包裹启动，不混用多会话\ 核内子指令节点仅统计字节，不计单指令耗时],
    bg: white, c: warn, w: 0.75pt)

  unit(draw, (dx + 0.30, 0.88), (dx + 6.60, 2.98),
    tiny[*Debugger 边界*\ 二维跨步指针（如 `rmsnorm`）标为 `not captured`\ 设备指令时间线、子函数隐藏参数穿透与聚类待开放\ 除零与负数开方等数学根因需依语句统计链人工判读],
    bg: white, c: warn, w: 0.75pt)

  content((W / 2, 0.18), anchor: "center",
    small[跨芯片工具链遵循“可证则报、不可证则明示留空”的设计准则，理解观测数据的来源与边界是正确解读报告的前提])
})
