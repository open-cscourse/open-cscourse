// 有栈协程与无栈协程内存布局对比、事件循环非阻塞铁律及慢消费者高低水位背压治理图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏 有栈与无栈协程对比 (0 .. 6.85)
  rect((0, 0), (6.85, 6.10), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.425, 5.80), anchor: "center", [*有栈协程与无栈协程底层机制对比*])

  unit(draw, (0.28, 3.16), (6.57, 5.38),
    align(center)[#small[*有栈协程（如 Go Goroutine）*]\ #v(3pt)
      #tiny[每个协程拥有 2 KiB 起可动态扩缩的私有微栈 \ 支持在任意深度嵌套的普通子函数内部直接挂起 \ 切换时在用户态保存并恢复通用寄存器与栈指针]],
    bg: white, c: ink, w: 0.8pt)

  unit(draw, (0.28, 0.28), (6.57, 2.86),
    align(center)[#small(text(fill: accent)[*无栈协程（如 Rust / C++20 / Python）*])\ #v(3pt)
      #tiny[编译器将 `async` 函数静态改写为状态机结构体 \ 协程帧仅存放跨 `await` 存活变量（数十至百字节） \ 直接复用事件循环线程调用栈，达成零栈切换开销]],
    new: true, w: 0.85pt)

  // 右栏 事件循环铁律与写缓冲背压 (7.15 .. 14.20)
  rect((7.15, 0), (14.20, 6.10), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.675, 5.80), anchor: "center", [*事件循环非阻塞铁律与写缓冲背压闭环*])

  unit(draw, (7.42, 4.22), (13.93, 5.40),
    align(center)[#small(text(fill: warn)[*工程铁律  严禁阻塞事件循环线程*])\ #v(2pt)
      #tiny[混入同步读盘、`sleep` 或重计算将冻结同线程 \ 上挂载的成千上万个并发连接协程]],
    bg: warn.lighten(93%), c: warn, w: 0.8pt)

  rect((7.42, 0.28), (13.93, 3.98), radius: 0.10, fill: white, stroke: 0.7pt + accent)
  content((10.675, 3.72), anchor: "center", tiny(text(fill: accent)[*慢消费者应用层有界写缓冲高低水位背压治理*]))

  unit(draw, (7.58, 2.05), (9.45, 3.40),
    align(center)[#small[*生产协程*]\ #v(2pt)
      #tiny[超水位挂起 \ `await drain`]],
    new: true)

  unit(draw, (9.80, 2.05), (11.88, 3.40),
    align(center)[#small[*有界写缓冲*]\ #v(2pt)
      #tiny[高水位暂停 \ 低水位恢复]],
    bg: accent.lighten(92%), c: accent)

  unit(draw, (12.23, 2.05), (13.78, 3.40),
    align(center)[#small[*慢客户端*]\ #v(2pt)
      #tiny[窗口满返 \ `EAGAIN`]],
    bg: warn.lighten(92%), c: warn)

  line((9.45, 2.72), (9.80, 2.72), stroke: 0.8pt + accent, mark: arrow(accent))
  line((11.88, 2.72), (12.23, 2.72), stroke: 0.8pt + warn, mark: arrow(warn))

  // 反向背压与恢复反馈箭头
  line((10.84, 2.05), (8.52, 2.05), stroke: (paint: ok_col, thickness: 0.8pt, dash: "dashed"), mark: arrow(ok_col))
  content((9.75, 1.80), anchor: "center", tiny(text(fill: ok_col)[排空至低水位后唤醒]))

  unit(draw, (7.58, 0.42), (13.78, 1.54),
    align(center)[#tiny[将下游接收窗口拥塞反向传导至上游生产协程 \ 防止待发队列无界堆积引发服务端内存耗尽]],
    bg: grey.lighten(40%), c: ink.lighten(30%), w: 0.65pt)
})
