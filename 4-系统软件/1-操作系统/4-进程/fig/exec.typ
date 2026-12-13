// 第 2 步：execve 换掉地址空间而留下内核里的记账。两栏里的每一项都由 ../code/p2.c 实测。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 上：地址空间被整个换掉
  rect((0, 3.3), (3.4, 5.5), radius: 0.08, stroke: 0.9pt + ink, fill: grey)
  content((1.7, 4.4), align(center, small[换之前的地址空间\ `global` 是 99\ 堆上占着 64 MiB\ 常驻 67216 KiB]))
  rect((5.2, 3.3), (8.6, 5.5), radius: 0.08, stroke: 0.9pt + accent, fill: accent.lighten(88%))
  content((6.9, 4.4), align(center, small[换之后的地址空间\ `global` 回到初值 7\ 堆没有了\ 常驻 1572 KiB]))
  line((3.4, 4.4), (5.2, 4.4), stroke: 1.2pt + accent, mark: arrow(accent))
  content((4.3, 4.55), anchor: "south", small(text(fill: accent)[`execve`]))
  content((9.0, 4.4), anchor: "west", box(width: 4.4cm, small[
    新的代码、数据、堆和栈按可执行文件重建，旧的一个字节也不留；按程序头表装载的细节属于链接与装载那一小节]))

  // 下：内核里的记账，分成保住的和没保住的
  rect((0, 0.2), (6.6, 2.7), radius: 0.08, stroke: 0.9pt + ink, fill: white)
  content((3.3, 2.5), small[留下来的（手册页：所有属性都保留，除了下一栏）])
  for (k, nm) in (
    "进程号 1874799、父进程号 1874792",
    "工作目录 /tmp",
    "普通描述符 10 还开着",
    "被忽略的信号掩码 0x800 原样",
    "用户与组、资源限制、进程组与会话",
  ).enumerate() {
    let y = 2.0 - k * 0.38
    rect((0.2, y), (6.4, y + 0.32), radius: 0.03, stroke: 0.5pt + ink, fill: grey)
    content((0.35, y + 0.16), anchor: "west", small(nm))
  }
  rect((7.0, 0.2), (13.4, 2.7), radius: 0.08, stroke: 0.9pt + warn, fill: white)
  content((10.2, 2.5), small(text(fill: warn)[没保住的]))
  for (k, nm) in (
    "带 O_CLOEXEC 的描述符 11 被关掉",
    "捕获的信号掩码 0x200 回到 0，处理函数作废",
    "内存映射、内存锁、atexit 注册的函数",
    "System V 共享内存段、POSIX 消息队列与信号量",
    "调用线程以外的全部线程",
  ).enumerate() {
    let y = 2.0 - k * 0.38
    rect((7.2, y), (13.2, y + 0.32), radius: 0.03, stroke: 0.5pt + warn, fill: warn.lighten(92%))
    content((7.35, y + 0.16), anchor: "west", small(nm))
  }
  content((0, -0.3), anchor: "west", small[
    描述符默认跨过 `execve` 继续开着，这正是重定向成立的前提；不想交出去的描述符要自己带上 `O_CLOEXEC`。])
})
