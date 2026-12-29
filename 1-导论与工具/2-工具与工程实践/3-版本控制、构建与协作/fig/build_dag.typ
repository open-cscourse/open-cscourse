// 构建有向无环图拓扑排序与增量重编脏传播剪枝
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧 构建有向无环图与脏传播剪枝
  rect((0.0, 0.25), (10.7, 5.95), radius: 0.14, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((5.35, 5.58), anchor: "center", small(text(fill: accent)[*构建有向无环图与仅修改 `ops.c` 时的脏传播剪枝*]))

  unit(draw, (0.3, 4.15), (3.1, 5.10), tiny[*`tensor.h`*\ 公共头文件], bg: white, c: ink)
  unit(draw, (0.3, 2.90), (3.1, 3.85), tiny[*`tensor.c`*\ 未修改], bg: white, c: ink)
  unit(draw, (0.3, 1.65), (3.1, 2.60), tiny[*`ops.c`*\ 已修改源码], bg: bad.lighten(88%), c: bad, w: 0.95pt)
  unit(draw, (0.3, 0.45), (3.1, 1.40), tiny[*`main.c`*\ 未修改], bg: white, c: ink)

  unit(draw, (4.2, 3.65), (7.1, 4.75), tiny[*`tensor.o`*\ 摘要命中跳过], bg: okc.lighten(90%), c: okc)
  unit(draw, (4.2, 2.05), (7.1, 3.15), tiny[*`ops.o`*\ 脏节点重编], bg: bad.lighten(88%), c: bad, w: 0.95pt)
  unit(draw, (4.2, 0.45), (7.1, 1.55), tiny[*`main.o`*\ 摘要命中跳过], bg: okc.lighten(90%), c: okc)

  unit(draw, (8.1, 1.95), (10.4, 3.25), tiny[*`runner`*\ 增量重链], bg: bad.lighten(88%), c: bad, w: 0.95pt)

  line((3.1, 4.62), (4.2, 4.35), stroke: (paint: ink, thickness: 0.7pt, dash: "dashed"), mark: arrow(ink))
  line((3.1, 4.52), (4.2, 2.85), stroke: (paint: ink, thickness: 0.7pt, dash: "dashed"), mark: arrow(ink))
  line((3.1, 4.42), (4.2, 1.25), stroke: (paint: ink, thickness: 0.7pt, dash: "dashed"), mark: arrow(ink))

  line((3.1, 3.38), (4.2, 4.05), stroke: 0.8pt + okc, mark: arrow(okc))
  line((3.1, 2.12), (4.2, 2.55), stroke: 1.05pt + bad, mark: arrow(bad))
  line((3.1, 0.92), (4.2, 0.95), stroke: 0.8pt + okc, mark: arrow(okc))

  line((7.1, 4.20), (8.1, 2.90), stroke: 0.8pt + okc, mark: arrow(okc))
  line((7.1, 2.60), (8.1, 2.60), stroke: 1.05pt + bad, mark: arrow(bad))
  line((7.1, 1.00), (8.1, 2.30), stroke: 0.8pt + okc, mark: arrow(okc))

  // 右侧 时间戳与动作哈希两代判据
  rect((11.1, 0.25), (16.6, 5.95), radius: 0.14, stroke: 0.85pt + ink, fill: grey.lighten(45%))
  content((13.85, 5.58), anchor: "center", small(text(fill: ink)[*增量过期判定演进*]))

  unit(draw, (11.4, 3.15), (16.3, 5.05),
    tiny[*时间戳 `mtime`（Make）*\ 配 `-MMD` 扫描头文件\ 切分支易虚假重编\ 仅改编译宏易漏编], bg: white, c: ink)

  unit(draw, (11.4, 0.65), (16.3, 2.75),
    tiny[*动作内容哈希（Bazel）*\ 命令参数与输入同算摘要\ 切回旧分支直接命中\ 支持跨机共享远程缓存], new: true)
})
