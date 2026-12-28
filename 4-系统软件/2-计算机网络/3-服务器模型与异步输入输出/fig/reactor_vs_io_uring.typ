// Reactor 就绪通知双系统调用与 Proactor / Linux io_uring 共享内存双环对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏 Reactor (0 .. 6.60)
  rect((0, 0), (6.60, 6.10), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.30, 5.80), anchor: "center", [*Reactor 就绪通知模式（`epoll`）*])

  unit(draw, (0.30, 4.35), (6.30, 5.42),
    align(center)[#small[*用户态事件循环线程*]\ #v(2pt)
      #tiny[先等就绪通知，再自行调 `read` / `write` 拷贝]],
    bg: white, c: ink)

  line((0.30, 3.66), (6.30, 3.66), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"))
  content((3.30, 3.86), anchor: "center", tiny(text(fill: warn)[用户态与内核态边界（每笔读写两次切换）]))

  line((1.85, 4.35), (1.85, 3.00), stroke: 0.85pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.65))
  content((1.85, 3.30), anchor: "center", tiny[`1. epoll_wait`])

  line((4.75, 4.35), (4.75, 3.00), stroke: 0.85pt + warn, mark: (start: "stealth", end: "stealth", fill: warn, scale: 0.65))
  content((4.75, 3.30), anchor: "center", tiny(text(fill: warn)[`2. read/write`]))

  unit(draw, (0.30, 1.78), (6.30, 2.95),
    align(center)[#small[*内核套接字缓冲与磁盘页缓存*]\ #v(2pt)
      #tiny[网络包支持就绪唤醒；普通文件缺页直接阻塞]],
    bg: white, c: ink)

  unit(draw, (0.30, 0.25), (6.30, 1.54),
    align(center)[#small(text(fill: warn)[*Reactor 的两项固有开销与局限*])\ #v(2pt)
      #tiny[每次读写经历两次系统调用切换 \ 本地普通磁盘文件读易同步冻结事件循环]],
    bg: warn.lighten(93%), c: warn)

  // 右栏 Proactor / io_uring (6.95 .. 14.20)
  rect((6.95, 0), (14.20, 6.10), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.575, 5.80), anchor: "center", [*Proactor 完成语义与 `io_uring` 共享双环*])

  unit(draw, (7.25, 4.45), (13.90, 5.42),
    align(center)[#small[*用户态应用进程*]\ #v(2pt)
      #tiny[无锁写入多条 SQE 请求，无锁读取 CQE 完成结果]],
    new: true)

  // 共享内存双环区
  rect((7.20, 2.08), (13.95, 4.05), radius: 0.10, fill: accent.lighten(93%), stroke: 0.85pt + accent)
  content((10.575, 3.82), anchor: "center", tiny(text(fill: accent)[*用户态与内核态 `mmap` 共享内存环形队列*]))

  unit(draw, (7.40, 2.24), (10.42, 3.55),
    align(center)[#small[*提交环（SQ）*]\ #v(2pt)
      #tiny[攒批放入网络收发 \ 与异步磁盘读请求]],
    bg: white, c: accent)

  unit(draw, (10.73, 2.24), (13.75, 3.55),
    align(center)[#small[*完成环（CQ）*]\ #v(2pt)
      #tiny[内核写回完成字节 \ 与请求上下文标识]],
    bg: white, c: ok_col)

  line((8.91, 4.45), (8.91, 3.55), stroke: 0.85pt + accent, mark: arrow(accent))
  line((12.24, 3.55), (12.24, 4.45), stroke: 0.85pt + ok_col, mark: arrow(ok_col))

  unit(draw, (7.25, 0.25), (13.90, 1.70),
    align(center)[#small[*内核异步引擎与预注册固定缓冲区*]\ #v(2pt)
      #tiny[单次 `io_uring_enter`（或 `SQPOLL`）批量异步执行 \ 预注册固定缓冲区免除每次 I/O 重复页表锁定开销]],
    bg: white, c: accent, w: 0.85pt)

  line((8.91, 2.24), (8.91, 1.70), stroke: 0.85pt + accent, mark: arrow(accent))
  line((12.24, 1.70), (12.24, 2.24), stroke: 0.85pt + ok_col, mark: arrow(ok_col))
})
