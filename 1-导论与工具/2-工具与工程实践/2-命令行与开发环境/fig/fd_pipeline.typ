// 1.2.2 进程文件描述符重定向与内核环形缓冲流式管道协同机制图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 上半部：单进程三路标准文件描述符与分流重定向
  rect((0, 3.45), (W, 6.10), radius: 0.12, fill: grey.lighten(55%), stroke: 0.7pt + ink.lighten(40%))
  content((0.25, 5.82), anchor: "west", small(text(fill: accent)[*上篇  单进程三路文件描述符（0 / 1 / 2）与数据诊断分流重定向*]))

  unit(draw, (0.30, 3.80), (3.30, 5.30),
    align(center)[*输入源*\ #tiny[键盘终端默认输入 \ 或 `< input.txt`]],
    new: false)

  unit(draw, (4.30, 3.65), (9.10, 5.50),
    align(center)[*运行中的用户态进程*\
      #tiny[`fd 0`（`stdin` 标准输入端）] \
      #tiny[`fd 1`（`stdout` 结构化结果流）] \
      #tiny[`fd 2`（`stderr` 告警与诊断流）]],
    new: true, w: 0.9pt)

  line((3.30, 4.55), (4.30, 4.55), stroke: 0.85pt + accent, mark: arrow(accent))
  content((3.80, 4.80), anchor: "center", tiny[`fd 0`])

  unit(draw, (10.30, 4.65), (13.90, 5.52),
    align(center)[*结果文件或下游管道*\ #tiny[`> result.csv` 干净载荷]],
    bg: okc.lighten(90%), c: okc)

  unit(draw, (10.30, 3.60), (13.90, 4.47),
    align(center)[*屏幕终端或错误日志*\ #tiny[`2> err.log` 排错记录]],
    bg: warn.lighten(92%), c: warn)

  line((9.10, 5.05), (10.30, 5.08), stroke: 0.85pt + okc, mark: arrow(okc))
  content((9.70, 5.30), anchor: "center", tiny(text(fill: okc)[`fd 1`]))

  line((9.10, 4.05), (10.30, 4.03), stroke: 0.85pt + warn, mark: arrow(warn))
  content((9.70, 4.28), anchor: "center", tiny(text(fill: warn)[`fd 2`]))

  // 下半部：多进程内核匿名管道流式协同
  rect((0, 0.10), (W, 3.18), radius: 0.12, fill: white, stroke: 0.75pt + accent)
  content((0.25, 2.90), anchor: "west", small(text(fill: accent)[*下篇  单一职责工具经内核环形缓冲区（匿名管道 `|`）并发流式处理海量文本*]))

  unit(draw, (0.25, 1.18), (2.55, 2.52),
    align(center)[*进程 A*\ #tiny[`grep "ERROR"` \ 按行过滤故障]],
    new: true)

  unit(draw, (3.00, 1.18), (5.45, 2.52),
    align(center)[*内核管道缓冲*\ #tiny[`64 KiB` 环形队列 \ 满则阻塞空则挂]],
    bg: grey, c: ink)

  unit(draw, (5.90, 1.18), (8.30, 2.52),
    align(center)[*进程 B*\ #tiny[`cut -d' ' -f3` \ 提取故障源列]],
    new: true)

  unit(draw, (8.75, 1.18), (11.20, 2.52),
    align(center)[*内核管道缓冲*\ #tiny[字节流边产边消 \ 零临时文件落盘]],
    bg: grey, c: ink)

  unit(draw, (11.65, 1.18), (13.95, 2.52),
    align(center)[*进程 C*\ #tiny[`sort | uniq -c` \ 归并统计频次]],
    bg: okc.lighten(90%), c: okc)

  line((2.55, 1.85), (3.00, 1.85), stroke: 0.85pt + accent, mark: arrow(accent))
  line((5.45, 1.85), (5.90, 1.85), stroke: 0.85pt + accent, mark: arrow(accent))
  line((8.30, 1.85), (8.75, 1.85), stroke: 0.85pt + accent, mark: arrow(accent))
  line((11.20, 1.85), (11.65, 1.85), stroke: 0.85pt + okc, mark: arrow(okc))

  unit(draw, (0.25, 0.25), (13.95, 0.96),
    align(center)[#tiny[*流式背压优势*  数十 GiB 日志逐行流经固定容量内核环形缓冲区，多核并发流水执行，免除全量读入引发的内存耗尽]],
    bg: accent.lighten(93%), c: accent, w: 0.65pt)
})
