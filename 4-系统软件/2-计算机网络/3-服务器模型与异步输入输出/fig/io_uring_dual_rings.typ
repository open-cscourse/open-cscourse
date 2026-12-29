// Reactor 就绪通知双系统调用对比异步完成模型 io_uring 提交环与完成环共享内存流水线。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：Reactor 就绪通知
  rect((0, 0), (5.0, 6.8), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + bad.lighten(25%))
  content((2.5, 6.38), anchor: "center", text(fill: bad)[Reactor 就绪模式])

  box_node(draw, (0.35, 4.40), (4.65, 5.75),
    [1. `epoll_wait` 等就绪\ #tiny[第 1 次特权级切换]], bg: white, c: bad)
  box_node(draw, (0.35, 2.55), (4.65, 3.90),
    [2. `recv` / `send` 搬运\ #tiny[第 2 次特权级切换]], bg: white, c: bad)
  box_node(draw, (0.35, 0.45), (4.65, 1.95),
    [普通文件报 `EPERM`\ #tiny[缺页读盘同步冻结循环]], bg: bad.lighten(92%), c: bad)

  line((2.50, 4.40), (2.50, 3.90), stroke: 0.8pt + bad, mark: arrow(bad))

  // 右栏：io_uring 共享双环异步完成
  rect((5.5, 0), (17.6, 6.8), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + accent.lighten(15%))
  content((11.55, 6.38), anchor: "center", text(fill: accent)[`io_uring` 共享双环异步完成流水线])

  box_node(draw, (5.85, 4.30), (8.75, 5.75),
    [用户态写 SQE\ #tiny[攒批零系统调用]], bg: white, c: accent)
  box_node(draw, (9.45, 4.30), (13.45, 5.75),
    [`mmap` 共享提交环 SQ\ #tiny[无锁推进尾指针]], bg: accent.lighten(90%), c: accent)
  box_node(draw, (14.15, 2.15), (17.25, 5.75),
    [内核异步执行\ #v(3pt) #tiny[单次 `enter` 或\ `SQPOLL` 零调用\ 统一网络与 NVMe]], bg: white, c: ok_col)

  box_node(draw, (9.45, 2.50), (13.45, 3.70),
    [预注册固定缓冲区\ #tiny[免逐包页表锁定]], bg: white, c: ink)

  box_node(draw, (9.45, 0.65), (13.45, 2.00),
    [`mmap` 共享完成环 CQ\ #tiny[回填 `user_data` 结果]], bg: accent.lighten(90%), c: ok_col)
  box_node(draw, (5.85, 0.65), (8.75, 2.00),
    [用户态收割 CQE\ #tiny[数据已在目标内存]], bg: white, c: ok_col)

  line((8.75, 5.02), (9.45, 5.02), stroke: 0.85pt + accent, mark: arrow(accent))
  line((13.45, 5.02), (14.15, 5.02), stroke: 0.85pt + accent, mark: arrow(accent))
  line((14.15, 2.40), (13.45, 1.45), stroke: 0.85pt + ok_col, mark: arrow(ok_col))
  line((9.45, 1.32), (8.75, 1.32), stroke: 0.85pt + ok_col, mark: arrow(ok_col))
})
