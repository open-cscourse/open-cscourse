// FlagPrism 编译期源码映射与运行期设备缓冲解耦架构图（依据 FlagPrism docs/design.md 绘制）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 顶层源码输入
  unit(draw, (1.8, 5.95), (12.4, 6.90),
    [*Python 侧 Triton 核函数与观测标注*\
     #tiny[`@triton.jit` 源码、`profiler.scope` 作用域与 `ftl.debug_collect_start/end`]],
    new: true, w: 0.9pt)

  // 中左：编译期静态路径
  rect((0, 2.25), (6.90, 5.45), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((3.45, 5.12), anchor: "center", text(fill: accent)[*编译期（FlagTree 前端与 MLIR 转换）*])

  unit(draw, (0.30, 3.80), (6.60, 4.88),
    tiny[*静态源码映射表（留在主机内存）*\ 分配紧凑整数 `statement_id` 与 `op_id`\ 记录源码文本、行号、类型、形状与地址空间],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (0.30, 2.48), (6.60, 3.58),
    tiny[*设备侧采集代码织入（编入核函数二进制）*\ 在目标 IR 节点旁插入统计与写缓冲指令\ 经隐藏参数 `debug_launch_hidden_arg` 传入地址],
    bg: white, c: accent, w: 0.75pt)

  // 中右：运行期动态路径
  let dx = 7.30
  rect((dx, 2.25), (W, 5.45), radius: 0.12, stroke: 0.85pt + warn, fill: warn.lighten(96%))
  content((dx + 3.45, 5.12), anchor: "center", text(fill: warn)[*运行期（加速卡执行与外部硬件探针）*])

  unit(draw, (dx + 0.30, 3.80), (dx + 6.60, 4.88),
    tiny[*设备端紧凑记录缓冲（Device Buffer）*\ 并发执行时仅向固定槽位写整数编号与数值\ 无需在显存中重复存放冗长的源码字符串],
    bg: white, c: warn, w: 0.75pt)

  unit(draw, (dx + 0.30, 2.48), (dx + 6.60, 3.58),
    tiny[*可选厂商硬件重放探针（如天数 `ixkn-cli`）*\ 在目标进程外部拦截并多次重放核函数\ 采集主机发射区间与硬件事件并导出 `.ixkn-rep`],
    bg: white, c: warn, w: 0.75pt)

  // 底层：主机侧解码与报告重建
  unit(draw, (0.6, 0.58), (13.6, 1.78),
    [*主机侧解码与多视图重建（Host Decoder & Viewer）*\
     #tiny[同步后拷回设备缓冲，按 `statement_id` / `op_id` 与主机端静态源码映射表关联拼接\
           输出 Hatchet 层次性能树（`.hatchet`）、逐语句调试报告（`.txt` / `.json`）、IR 日志与 `.npy` 转储]],
    bg: grey.lighten(35%), c: ink, w: 0.85pt)

  line((5.4, 5.95), (3.45, 5.45), stroke: 0.85pt + accent, mark: arrow(accent))
  line((8.8, 5.95), (dx + 3.45, 5.45), stroke: 0.85pt + warn, mark: arrow(warn))
  line((6.60, 3.03), (dx + 0.30, 4.34), stroke: (paint: ink, thickness: 0.8pt, dash: "dashed"), mark: arrow(ink))
  line((3.45, 2.25), (4.5, 1.78), stroke: 0.85pt + accent, mark: arrow(accent))
  line((dx + 3.45, 2.25), (9.7, 1.78), stroke: 0.85pt + warn, mark: arrow(warn))

  content((W / 2, 0.16), anchor: "center",
    small[把“静态源码语义”留在主机、把“紧凑数值记录”放在设备，是经过多层编译变换后仍能精确还原源码行号的关键])
})
