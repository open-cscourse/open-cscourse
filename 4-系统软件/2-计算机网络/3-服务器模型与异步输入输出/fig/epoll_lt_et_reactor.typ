// select/poll 与 epoll 复杂度对比、LT 与 ET 触发语义及主从多 Reactor 架构图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏 (0 .. 7.35)
  rect((0, 0), (7.35, 6.20), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.675, 5.90), anchor: "center", [*I/O 多路复用复杂度演进与触发模式*])

  // 左上 poll vs epoll
  unit(draw, (0.22, 4.45), (7.13, 5.62),
    align(center)[#small(text(fill: warn)[*`select` / `poll` 无状态全量轮询  $O(N)$*]) \ #v(2pt)
      #tiny[每次调用将 $N$ 个描述符拷入内核并逐一线性扫描 \ 有效吞吐随海量空闲长连接总数 $N$ 增长而崩溃]],
    bg: warn.lighten(93%), c: warn, w: 0.8pt)

  unit(draw, (0.22, 3.05), (7.13, 4.30),
    align(center)[#small(text(fill: accent)[*Linux `epoll` 红黑树加中断就绪链表  $O(K)$*]) \ #v(2pt)
      #tiny[`epoll_ctl` 红黑树持久维护 $N$ 项；网卡中断回调推入 \ 双向就绪链表，`epoll_wait` 仅取活跃 $K$ 项（$K \ll N$）]],
    new: true, w: 0.85pt)

  // 左下 LT vs ET
  rect((0.22, 0.20), (7.13, 2.88), radius: 0.10, fill: white, stroke: 0.65pt + ink.lighten(35%))
  content((3.675, 2.62), anchor: "center", tiny[*到达 8 KiB 单次仅读 4 KiB 时的触发语义对比*])

  unit(draw, (0.38, 0.34), (3.55, 2.38),
    align(center)[#small(text(fill: accent)[*水平触发（LT）*]) \ #v(3pt)
      #tiny[缓冲非空即持续就绪 \ 下轮调用会再次唤醒 \ 容错高，属默认模式]],
    new: true)

  unit(draw, (3.80, 0.34), (6.97, 2.38),
    align(center)[#small(text(fill: warn)[*边缘触发（ET）*]) \ #v(3pt)
      #tiny[仅状态跳变通知一次 \ 须循环读直至 `EAGAIN` \ 漏读则残留永久滞留]],
    bg: warn.lighten(93%), c: warn)

  // 右栏 (7.65 .. 14.20) 主从多 Reactor
  rect((7.65, 0), (14.20, 6.20), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.925, 5.90), anchor: "center", [*主从多 Reactor 多核扩展架构*])

  unit(draw, (8.10, 4.48), (13.75, 5.58),
    align(center)[#small[*Main Reactor（主反应堆）*]\ #v(2pt)
      #tiny[独立 `epoll` 监听端口，`accept` 后轮询派发]],
    new: true, w: 0.85pt)

  unit(draw, (7.90, 2.35), (10.72, 3.82),
    align(center)[#small[*Sub-Reactor 1*]\ #v(2pt)
      #tiny[绑核独立 `epoll` \ 非阻塞读写分帧]],
    new: false, c: accent)

  unit(draw, (11.13, 2.35), (13.95, 3.82),
    align(center)[#small[*Sub-Reactor P*]\ #v(2pt)
      #tiny[绑核独立 `epoll` \ 各核连接零锁隔离]],
    new: false, c: accent)

  line((9.80, 4.48), (9.31, 3.82), stroke: 0.8pt + accent, mark: arrow(accent))
  line((12.05, 4.48), (12.54, 3.82), stroke: 0.8pt + accent, mark: arrow(accent))
  content((10.925, 4.15), anchor: "center", tiny(text(fill: accent)[派发新连接]))

  unit(draw, (8.05, 0.35), (13.80, 1.62),
    align(center)[#small[*业务工作线程池（Worker Pool）*]\ #v(2pt)
      #tiny[卸载重计算与阻塞查询，算完回投发送队列]],
    bg: white, c: ink)

  line((9.31, 2.35), (9.80, 1.62), stroke: 0.8pt + ink, mark: arrow(ink))
  line((12.54, 2.35), (12.05, 1.62), stroke: 0.8pt + ink, mark: arrow(ink))
  content((10.925, 1.98), anchor: "center", tiny[移交耗时任务])
})
