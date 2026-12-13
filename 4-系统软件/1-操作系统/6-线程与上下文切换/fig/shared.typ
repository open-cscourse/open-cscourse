// 第 0 步：一个进程里的两条线程共享什么、各有什么。灰色的那一栏是整个进程只有一份的，
// 蓝色的两栏是每条线程各有一份的。实测结论来自 ../code/t0.c 的 state 模式。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 进程这一侧：地址空间与内核里的记账，全进程共用
  unit(draw, (0, 0), (4.6, 4.3), none)
  content((2.3, 4.45), anchor: "south", small[一个进程（线程组），进程号只有一个])
  let row(y, h, body) = unit(draw, (0.2, y), (4.4, y + h), small(body), bg: white)
  row(3.5, 0.6, [代码段与只读数据])
  row(2.8, 0.6, [全局变量与静态数据])
  row(2.1, 0.6, [堆：`malloc` 拿到的对象])
  row(1.4, 0.6, [打开的文件描述符表])
  row(0.7, 0.6, [工作目录、信号处理函数、用户与组])
  row(0.0, 0.6, [页表：一套地址翻译])

  // 线程这一侧：每条各有一份
  for (i, nm) in ((0, [线程 1]), (1, [线程 2])) {
    let x = 5.6 + i * 2.9
    unit(draw, (x, 0), (x + 2.6, 4.3), none, new: true)
    content((x + 1.3, 4.45), anchor: "south", small(text(fill: accent, nm)))
    let r2(y, h, body) = unit(draw, (x + 0.2, y), (x + 2.4, y + h), small(body), new: true, bg: white)
    r2(3.5, 0.6, [线程号 `gettid`])
    r2(2.6, 0.8, [通用寄存器与\ 程序计数器])
    r2(1.7, 0.8, [自己的栈\ 与局部变量])
    r2(1.0, 0.6, [`errno`])
    r2(0.3, 0.6, [信号掩码])
  }
  line((4.6, 2.15), (5.55, 2.15), stroke: 0.8pt + accent, mark: arrow(accent))
  content((5.1, 2.3), anchor: "south", small(text(fill: accent, [共用])))
})
