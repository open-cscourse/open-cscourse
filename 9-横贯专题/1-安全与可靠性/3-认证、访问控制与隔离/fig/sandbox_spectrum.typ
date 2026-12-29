// 9.1.3 四层纵深沙箱隔离边界、跨界延迟与宿主机内核攻击面权衡。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  boxnode(draw, (0.0, 1.4), (4.0, 5.8),
    [进程内 SFI \ #small[(WebAssembly)] \ #v(4pt) #small[掩码 `addr & mask` \ 跨界调用约 4 ns \ 共享同进程页表]],
    bg: blue_f, c: blue_s)

  boxnode(draw, (4.4, 1.4), (8.4, 5.8),
    [系统调用过滤 \ #small[(`seccomp-bpf`)] \ #v(4pt) #small[内核入口白名单 \ 跨进程约 2.5 us \ 共享宿主宏内核]],
    bg: grey_f, c: blue_s)

  boxnode(draw, (8.8, 1.4), (12.8, 5.8),
    [容器命名空间 \ #small[(Namespaces)] \ #v(4pt) #small[隔离视图与配额 \ 毫秒级进程拉起 \ 仍暴露内核接口]],
    bg: orange_f.lighten(40%), c: orange_s)

  boxnode(draw, (13.2, 1.4), (17.2, 5.8),
    [轻量微虚拟机 \ #small[(MicroVM / gVisor)] \ #v(4pt) #small[独立精简客体核 \ 百毫秒硬件隔离 \ 宿主暴露面极小]],
    bg: green_f, c: green_s)

  // 底部递进权衡坐标轴
  line((0.4, 0.5), (16.8, 0.5), stroke: 1.0pt + grey_s, mark: arrow(grey_s))
  content((8.6, 0.9), anchor: "center", small(text(fill: grey_s)[自左向右跨边界调用与启动开销递增，共享宿主机内核暴露攻击面递减]))
})
