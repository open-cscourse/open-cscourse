// FlagPrism 在天数智芯 BI-V150 路径上的已实现能力与工程边界汇总图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 左列：已验证可用能力
  rect((0, 0.60), (6.85, 5.55), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((3.42, 5.20), anchor: "center", text(fill: accent)[*BI-V150 实测可直接依赖的能力*])

  unit(draw, (0.35, 3.15), (6.50, 4.82),
    tiny[*Profiler 已就绪项*\ 主机侧核函数发射耗时（单次直跑与重放累加）\ 核内 `tt.load` / `tt.store` 指令读写字节分解\ 脚本显式注入的访存量 `bytes` 与运算量 `flops32`],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (0.35, 0.90), (6.50, 2.85),
    tiny[*Debugger 已就绪项*\ 语句级 `nan` / `inf` / `zero` 计数与统计量\ 二级全量张量 `.npy` 转储与逐通道精确检索\ 一维连续指针（如 `vector_add`）的完整步长\ 与跨度访存摘要],
    bg: white, c: accent, w: 0.75pt)

  // 右列：当前平台边界
  let dx = 7.35
  rect((dx, 0.60), (W, 5.55), radius: 0.12, stroke: 0.85pt + warn, fill: warn.lighten(96%))
  content((dx + 3.42, 5.20), anchor: "center", text(fill: warn)[*当前平台边界与使用禁区*])

  unit(draw, (dx + 0.35, 3.15), (dx + 6.50, 4.82),
    tiny[*Profiler 边界*\ 缺乏卡内硬件计时、实测带宽与占用率计数器\ P-2 纯 Python 会话接口写出空树且与 CLI 互斥\ 子指令节点无耗时数据，仅作访存字节分解],
    bg: white, c: warn, w: 0.75pt)

  unit(draw, (dx + 0.35, 0.90), (dx + 6.50, 2.85),
    tiny[*Debugger 边界*\ 二维行步长指针（如 `rmsnorm`）无法静态证明\ 连续性，主动标记 `not captured` 拒绝猜测\ 工具仅输出异常统计链，仍需开发者人工判读],
    bg: white, c: warn, w: 0.75pt)

  content((W / 2, 0.18), anchor: "center",
    small[跨芯片生态工具链普遍遵循“可证则报、不可证则留空”的保守原则，看懂边界与看懂数字同等重要])
})
