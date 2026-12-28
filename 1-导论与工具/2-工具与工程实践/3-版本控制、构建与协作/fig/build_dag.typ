// 多源文件构建有向无环图与局部修改增量重编传播路径示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 左侧 构建 DAG 增量传播演示区
  rect((0, 0.62), (9.45, 5.95), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((4.72, 5.65), anchor: "center", text(fill: accent)[*构建有向无环图（Build DAG）与仅修改 `ops.c` 时的增量传播*])

  // 第一列 头文件与源文件
  unit(draw, (0.22, 4.42), (2.48, 5.22), tiny[*`tensor.h`*\ 公共声明（未改）], bg: white, c: ink, w: 0.75pt)
  unit(draw, (0.22, 3.26), (2.48, 4.06), tiny[*`tensor.c`*\ 存储实现（未改）], bg: white, c: ink, w: 0.75pt)
  unit(draw, (0.22, 2.10), (2.48, 2.90), tiny[*`ops.c`*\ 算子实现（已修改）], bg: warn.lighten(88%), c: warn, w: 0.9pt)
  unit(draw, (0.22, 0.94), (2.48, 1.74), tiny[*`main.c`*\ 入口程序（未改）], bg: white, c: ink, w: 0.75pt)

  // 第二列 目标文件 .o
  unit(draw, (3.48, 3.85), (6.12, 4.75), tiny[*`tensor.o`*\ 输入未变 命中跳过], bg: okc.lighten(90%), c: okc, w: 0.8pt)
  unit(draw, (3.48, 2.38), (6.12, 3.28), tiny[*`ops.o`*\ 依赖失效 增量重编], bg: warn.lighten(88%), c: warn, w: 0.9pt)
  unit(draw, (3.48, 0.94), (6.12, 1.84), tiny[*`main.o`*\ 输入未变 命中跳过], bg: okc.lighten(90%), c: okc, w: 0.8pt)

  // 第三列 最终链接产物
  unit(draw, (7.02, 2.28), (9.22, 3.38), tiny[*`runner`*\ 可执行文件\ 触发增量重链], bg: warn.lighten(88%), c: warn, w: 0.9pt)

  // 头文件依赖边
  line((2.48, 4.82), (3.48, 4.45), stroke: (paint: ink, thickness: 0.7pt, dash: "dashed"), mark: arrow(ink))
  line((2.48, 4.72), (3.48, 3.05), stroke: (paint: ink, thickness: 0.7pt, dash: "dashed"), mark: arrow(ink))
  line((2.48, 4.62), (3.48, 1.60), stroke: (paint: ink, thickness: 0.7pt, dash: "dashed"), mark: arrow(ink))

  // 源文件编译边
  line((2.48, 3.66), (3.48, 4.18), stroke: 0.75pt + okc, mark: arrow(okc))
  line((2.48, 2.50), (3.48, 2.83), stroke: 1.05pt + warn, mark: arrow(warn))
  line((2.48, 1.34), (3.48, 1.34), stroke: 0.75pt + okc, mark: arrow(okc))

  // 链接边
  line((6.12, 4.30), (7.02, 3.08), stroke: 0.75pt + okc, mark: arrow(okc))
  line((6.12, 2.83), (7.02, 2.83), stroke: 1.05pt + warn, mark: arrow(warn))
  line((6.12, 1.39), (7.02, 2.58), stroke: 0.75pt + okc, mark: arrow(okc))

  // 右侧 两种增量判定机制演进对比
  let rx = 9.72
  rect((rx, 0.62), (W, 5.95), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(40%))
  content((rx + 2.24, 5.65), anchor: "center", text(fill: ink)[*两代增量判定机制对比*])

  unit(draw, (rx + 0.24, 3.35), (W - 0.24, 5.28),
    tiny[*时间戳比对（经典 Make）*\ 依赖 `mtime` 晚于目标则重编\ 配 `-MMD` 自动追踪头文件\ 切分支改时间戳易触发假重编\ 仅改编译宏开关易发生漏重编],
    bg: white, c: ink, w: 0.75pt)

  unit(draw, (rx + 0.24, 0.94), (W - 0.24, 3.05),
    tiny[*动作内容哈希（Bazel / 缓存）*\ 命令参数与输入内容同算摘要\ 切回旧分支直接命中历史缓存\ 支持跨开发机与容器远程共享],
    new: true, w: 0.85pt)

  content((W / 2, 0.22), anchor: "center",
    small[调度器按拓扑序自底向上遍历依赖图，互不依赖的就绪编译节点可分发至多核并行执行，未波及子图零开销跳过])
})
