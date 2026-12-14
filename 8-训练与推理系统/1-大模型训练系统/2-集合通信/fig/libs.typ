// 第 5 步：集合通信库在软件栈里的位置，以及一次集合通信从初始化到执行的四个阶段。
// 阶段的划分与库的分工引自 FlagCX 的公开技术报告与 NCCL 的文档，见正文的参考来源。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左边：软件栈
  let layers = (
    [训练框架 PyTorch、Megatron-LM、FlagScale],
    [集合通信库 MPI、NCCL、HCCL、Gloo、FlagCX],
    [互连与网络协议 NVLink、PCIe、InfiniBand、RoCE],
    [加速器与网卡],
  )
  for (i, t) in layers.enumerate() {
    unit(draw, (0, 2.4 - i * 0.68), (5.0, 2.4 - i * 0.68 + 0.52), tiny(t), new: i == 1,
      w: if i == 1 { 1.2pt } else { 0.8pt })
  }
  // 右边：一次集合通信的四个阶段
  let steps = (
    [① 用唯一标识与带外引导让各进程建立连接],
    [② 由各设备的 PCI 路径探测出拓扑树],
    [③ 在拓扑上搜出通信路径并建立通道],
    [④ 执行算子，按消息大小选算法与协议],
  )
  for (i, t) in steps.enumerate() {
    unit(draw, (5.8, 2.4 - i * 0.68), (11.2, 2.4 - i * 0.68 + 0.52), tiny(t),
      bg: accent.lighten(94% - i * 4%))
    if i < 3 {
      line((8.5, 2.4 - i * 0.68), (8.5, 2.4 - i * 0.68 - 0.16), mark: arrow(accent),
        stroke: 0.6pt + accent)
    }
  }
  content((0, -0.5), anchor: "north-west", note(11.2cm)[通信库把“一次全归约”翻译成这台机器上具体的收发：它探测到的拓扑决定了环怎么嵌、树怎么建，而消息大小决定了选环形还是树形、选哪一种协议。跨芯片的场合再加一层抽象，把厂商通信库、设备运行时与网络传输分开，一套接口支持多种芯片。])
})
