// 单线程阻塞、预分配有界线程池与每连接一线程的 C10K/C10M 四重硬瓶颈对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏外框 (0 .. 6.85)
  rect((0, 0), (6.85, 6.10), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.425, 5.80), anchor: "center", [*从单连接阻塞到有界预分配线程池*])

  // 左上半区 单连接迭代阻塞
  rect((0.20, 3.20), (6.65, 5.48), radius: 0.10, fill: white, stroke: 0.65pt + warn.lighten(30%))
  content((3.425, 5.23), anchor: "center", tiny(text(fill: warn)[*单线程迭代阻塞（慢客户端拖垮全局）*]))

  unit(draw, (0.35, 3.92), (2.05, 4.95),
    [#small[*慢客户端*]\ #tiny[延迟发包]], bg: warn.lighten(90%), c: warn)
  unit(draw, (2.40, 3.92), (4.42, 4.95),
    [#small[*唯一线程*]\ #tiny[卡在 `recv`]], bg: warn.lighten(92%), c: warn)
  unit(draw, (4.77, 3.92), (6.50, 4.95),
    [#small[*全连接队列*]\ #tiny[后续积压]], bg: grey, c: ink)

  line((2.05, 4.43), (2.40, 4.43), stroke: 0.8pt + warn, mark: arrow(warn))
  line((4.77, 4.43), (4.42, 4.43), stroke: (paint: ink.lighten(30%), thickness: 0.8pt, dash: "dashed"), mark: arrow(ink.lighten(30%)))
  content((3.425, 3.53), anchor: "center", tiny(text(fill: warn)[慢连接独占线程，其余就绪连接无法被及时接收]))

  // 左下半区 预分配有界线程池
  rect((0.20, 0.20), (6.65, 2.98), radius: 0.10, fill: white, stroke: 0.65pt + accent.lighten(20%))
  content((3.425, 2.73), anchor: "center", tiny(text(fill: accent)[*主线程分发加有界队列与固定线程池*]))

  unit(draw, (0.35, 1.08), (2.02, 2.38),
    [#small[*分发线程*]\ #tiny[`accept` 接收\ 新建连接]], new: true)
  unit(draw, (2.34, 1.08), (4.30, 2.38),
    [#small[*有界队列*]\ #tiny[上限 $Q$ 满额\ 即拒防耗尽]], new: false)
  unit(draw, (4.62, 1.08), (6.50, 2.38),
    [#small[*固定池* $M$]\ #tiny[预建工作线程\ 并发服务]], new: true)

  line((2.02, 1.73), (2.34, 1.73), stroke: 0.8pt + accent, mark: arrow(accent))
  line((4.30, 1.73), (4.62, 1.73), stroke: 0.8pt + accent, mark: arrow(accent))
  content((3.425, 0.58), anchor: "center", tiny[防内存耗尽，但并发长连接上限受限于池容量 $M$])

  // 右栏外框 (7.15 .. 14.20)
  rect((7.15, 0), (14.20, 6.10), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.675, 5.80), anchor: "center", [*每连接一线程的 C10K / C10M 四重硬瓶颈*])

  let cards = (
    (4.26, [*1. 用户栈与内核栈内存墙*],
      [每线程占 MB 级用户栈虚拟区与 16 KiB 内核栈 \ 十万并发线程仅栈空间便耗尽数十至上百 GB 内存], warn),
    (2.91, [*2. 高频线程上下文切换与调度墙*],
      [万级活跃线程争抢少量物理核，频繁保存与恢复 \ 寄存器及内核调度队列开销吞噬有效业务算力], warn),
    (1.56, [*3. 多级缓存与页表转译缓冲污染*],
      [高频跨栈切换反复冲刷 L1/L2 指令与数据缓存 \ 局部性丧失导致访存停顿与页表转译失效率激增], ink),
    (0.20, [*4. 共享业务状态互斥锁争用*],
      [海量线程并发读写全局会话表，引发互斥锁排队 \ 休眠唤醒风暴与多核缓存一致性总线流量激增], ink),
  )

  for (y, title, desc, col) in cards {
    unit(draw, (7.40, y), (13.95, y + 1.20),
      align(center)[#small(text(fill: col)[#title]) \ #v(2pt) #tiny(desc)],
      bg: if col == warn { warn.lighten(93%) } else { white },
      c: col, w: 0.8pt)
  }
})
