// 1.2.4 并发、内核与分布式三类复杂环境排错架构对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 4.42
  let gap = 0.44
  let W = 3 * cw + 2 * gap  // 14.14 cm

  // 左栏：多线程并发排错
  let x1 = 0.0
  unit(draw, (x1, 4.95), (x1 + cw, 5.75),
    align(center)[*一、多线程并发排错*\ #tiny[克服断点扰动时序的海森堡缺陷]],
    bg: warn.lighten(90%), c: warn, w: 0.85pt)

  unit(draw, (x1, 3.05), (x1 + cw, 4.65),
    align(center)[*线程消毒器（TSan）*\
      #tiny[编译期插桩每次内存读写与锁操作 \ 为每条线程与内存字维护向量时钟 \ 动态捕获缺乏同步偏序的并发写读]],
    new: true, w: 0.85pt)

  line((x1 + cw / 2, 3.03), (x1 + cw / 2, 2.57), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (x1, 0.85), (x1 + cw, 2.55),
    align(center)[*确定性录制重放（`rr`）*\
      #tiny[单核绑核录制系统调用、异步信号 \ 与硬件指令退休计数的精确边界 \ 支持无限次重放与反向继续执行]],
    new: false, w: 0.85pt)

  // 中栏：内核与裸机远程交叉调试
  let x2 = cw + gap
  unit(draw, (x2, 4.95), (x2 + cw, 5.75),
    align(center)[*二、内核与裸机远程调试*\ #tiny[目标环境无宿主操作系统支撑]],
    bg: warn.lighten(90%), c: warn, w: 0.85pt)

  unit(draw, (x2, 3.25), (x2 + cw, 4.65),
    align(center)[*开发主机侧（交叉 GDB）*\
      #tiny[加载带 DWARF 符号的内核映像 \ 解析源码行号、页表与调用栈]],
    new: true, w: 0.85pt)

  line((x2 + cw / 2 - 0.35, 3.23), (x2 + cw / 2 - 0.35, 2.47), stroke: 0.8pt + accent, mark: arrow(accent))
  line((x2 + cw / 2 + 0.35, 2.47), (x2 + cw / 2 + 0.35, 3.23), stroke: 0.8pt + ink, mark: arrow(ink))
  content((x2 + cw / 2 + 0.55, 2.85), anchor: "west", tiny[远程串行协议 \ RSP 读写命令])

  unit(draw, (x2, 0.85), (x2 + cw, 2.45),
    align(center)[*目标侧（QEMU 或硬件调试桩）*\
      #tiny[内置调试桩冻结虚拟处理器核 \ 响应内存读写、断点与单步请求 \ 配合无锁环形缓冲区输出串口日志]],
    new: false, w: 0.85pt)

  // 右栏：分布式与异构系统溯源
  let x3 = 2 * (cw + gap)
  unit(draw, (x3, 4.95), (x3 + cw, 5.75),
    align(center)[*三、分布式与异构追踪*\ #tiny[跨机器物理时钟偏斜与异步流交织]],
    bg: warn.lighten(90%), c: warn, w: 0.85pt)

  unit(draw, (x3, 3.05), (x3 + cw, 4.65),
    align(center)[*全局上下文透传*\
      #tiny[入口网关签发唯一追踪号 `TraceID` \ 每次跨节点调用派生子跨度 `SpanID` \ 经网络报文头与设备流元数据传递]],
    new: true, w: 0.85pt)

  line((x3 + cw / 2, 3.03), (x3 + cw / 2, 2.57), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (x3, 0.85), (x3 + cw, 2.55),
    align(center)[*逻辑时钟与因果树汇聚*\
      #tiny[附加单调递增的兰波特逻辑时间戳 \ 消除多机墙上时钟漂移造成的倒序 \ 还原调用有向图定位最深首发错误]],
    new: false, w: 0.85pt)

  // 底部统一方法论横条
  unit(draw, (0, -0.18), (W, 0.66),
    align(center)[#tiny[*跨场景共性规律*，当直接挂载交互断点不可行或会扰乱并发时序时 \ 将非确定性并发与跨节点异步执行转化为可确定重放轨迹或带逻辑时钟偏序的结构化事件流]],
    bg: grey, c: ink, w: 0.75pt)
})
