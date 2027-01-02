// 图 2：多级管道文件描述符表与 dup2 管道缓冲布线。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 三个子进程阶段框（上排）
  let stages = (
    (0.3, "阶段 1：`sort`", "fd 0: in.txt", "fd 1: pipe0 写端"),
    (5.2, "阶段 2：`uniq -c`", "fd 0: pipe0 读端", "fd 1: pipe1 写端"),
    (10.1, "阶段 3：`wc -l`", "fd 0: pipe1 读端", "fd 1: out.txt"),
  )

  for (x, title, fd0, fd1) in stages {
    rect((x, 3.30), (x + 3.9, 5.85), radius: 0.12, fill: accent.lighten(95%), stroke: 0.85pt + accent)
    content((x + 1.95, 5.50), anchor: "center", text(fill: accent)[*#title*])
    unit(draw, (x + 0.25, 4.45), (x + 3.65, 5.15), tiny[#fd0], bg: white, c: ink, w: 0.7pt)
    unit(draw, (x + 0.25, 3.55), (x + 3.65, 4.25), tiny[#fd1], bg: white, c: ink, w: 0.7pt)
  }

  // 下排：内核管道环形缓冲区与文件对象
  unit(draw, (0.3, 1.05), (2.7, 2.15),
    [*`in.txt`*\ #tiny[`O_RDONLY`]],
    bg: grey.lighten(30%), c: ink, w: 0.8pt)

  unit(draw, (3.25, 1.05), (6.85, 2.15),
    [*内核 `pipe 0` 缓冲区*\ #tiny[环形 FIFO（默认 64 KiB）]],
    new: true, w: 0.9pt)

  unit(draw, (8.15, 1.05), (11.75, 2.15),
    [*内核 `pipe 1` 缓冲区*\ #tiny[环形 FIFO（默认 64 KiB）]],
    new: true, w: 0.9pt)

  unit(draw, (12.2, 1.05), (14.2, 2.15),
    [*`out.txt`*\ #tiny[`O_TRUNC`]],
    bg: grey.lighten(30%), c: ink, w: 0.8pt)

  // 数据流连线
  // in.txt -> stage1 fd0
  line((1.5, 2.15), (1.5, 3.30), stroke: 0.85pt + ink, mark: arrow(ink))

  // stage1 fd1 -> pipe0
  line((3.5, 3.55), (4.35, 2.15), stroke: 0.9pt + accent, mark: arrow(accent))
  content((3.45, 2.78), anchor: "center", tiny[`dup2` 写])

  // pipe0 -> stage2 fd0
  line((5.75, 2.15), (6.0, 3.30), stroke: 0.9pt + accent, mark: arrow(accent))
  content((6.50, 2.78), anchor: "center", tiny[`dup2` 读])

  // stage2 fd1 -> pipe1
  line((8.4, 3.55), (9.25, 2.15), stroke: 0.9pt + accent, mark: arrow(accent))
  content((8.35, 2.78), anchor: "center", tiny[`dup2` 写])

  // pipe1 -> stage3 fd0
  line((10.65, 2.15), (10.9, 3.30), stroke: 0.9pt + accent, mark: arrow(accent))
  content((11.40, 2.78), anchor: "center", tiny[`dup2` 读])

  // stage3 fd1 -> out.txt
  line((13.2, 3.55), (13.2, 2.15), stroke: 0.85pt + ink, mark: arrow(ink))

  // 底部关键提醒
  content((7.25, 0.42), anchor: "center",
    text(fill: warn, size: 7.8pt)[父进程与各子进程在 `dup2` 后必须关闭全部冗余管道端，写端引用归零下游才会收到 EOF])
})
