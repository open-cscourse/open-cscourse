// 从高级算法与框架、编译器与操作系统、指令集架构到微架构与物理器件的跨层抽象栈。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧：五层沙漏抽象栈（窄腰在中间第 3 层）
  box_node(draw, (0.3, 6.55), (11.3, 7.95),
    [*高级算法与应用框架*\ #small[脚本程序与大模型推理任务]],
    fill_c: soft, stroke_c: ink)

  box_node(draw, (0.9, 4.95), (10.7, 6.35),
    [*编译器与操作系统*\ #small[编译链接、虚拟内存与协议栈]],
    fill_c: white, stroke_c: ink)

  box_node(draw, (1.85, 3.35), (9.75, 4.75),
    [*指令集（ISA）与加速器契约*\ #small[软硬件窄腰：稳定语义并解耦实现]],
    fill_c: accent.lighten(88%), stroke_c: accent, w: 1.05pt)

  box_node(draw, (0.9, 1.75), (10.7, 3.15),
    [*微架构、存储与互连*\ #small[流水线、张量核、缓存与 HBM]],
    fill_c: white, stroke_c: ink)

  box_node(draw, (0.3, 0.15), (11.3, 1.55),
    [*数字逻辑与物理器件*\ #small[逻辑门网络与 CMOS 开关翻转]],
    fill_c: soft, stroke_c: ink)

  // 右侧：双向跨层作用（向下解释展开，向上物理穿透）
  line((12.0, 7.55), (12.0, 4.45), stroke: 1.1pt + accent, mark: arr(accent))
  box_node(draw, (12.45, 4.65), (17.35, 7.35),
    [*自顶向下解释*\ #small[上层一步展开为\ 底层万步状态翻转]],
    fill_c: accent.lighten(92%), stroke_c: accent)

  line((12.0, 0.55), (12.0, 3.65), stroke: 1.1pt + bad, mark: arr(bad))
  box_node(draw, (12.45, 0.75), (17.35, 3.45),
    [#text(fill: bad)[*物理约束穿透*]\ #small[延迟与故障向上\ 影响吞吐与可靠性]],
    fill_c: bad.lighten(93%), stroke_c: bad)
})
