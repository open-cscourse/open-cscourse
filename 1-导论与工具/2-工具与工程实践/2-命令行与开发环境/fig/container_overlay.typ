// 1.2.2 硬件虚拟机全栈模拟与容器共享内核隔离及 OverlayFS 分层写时复制架构对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏：传统硬件虚拟机（宽 4.10，内框宽 3.60 -> tiny 每行最多 12 字）
  rect((0, 0.15), (4.10, 6.25), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink)
  content((2.05, 5.95), anchor: "center", small[*传统硬件虚拟机栈*])

  unit(draw, (0.25, 4.70), (1.95, 5.60),
    align(center)[*应用 A*\ #tiny[运行库 A]], new: false)
  unit(draw, (2.15, 4.70), (3.85, 5.60),
    align(center)[*应用 B*\ #tiny[运行库 B]], new: false)

  unit(draw, (0.25, 3.45), (1.95, 4.50),
    align(center)[*客户内核*\ #tiny[`Guest OS`]], bg: warn.lighten(92%), c: warn)
  unit(draw, (2.15, 3.45), (3.85, 4.50),
    align(center)[*客户内核*\ #tiny[`Guest OS`]], bg: warn.lighten(92%), c: warn)

  unit(draw, (0.25, 2.00), (3.85, 3.25),
    align(center)[*监控器 `Hypervisor`*\
      #tiny[全套虚拟硬件模拟 \ 二级页表地址转换]],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (0.25, 0.40), (3.85, 1.75),
    align(center)[*宿主机与物理硬件*\
      #tiny[启动耗时达数十秒 \ 内存开销达 GiB 级]],
    new: false)

  // 中栏：共享内核容器虚拟化（宽 4.55，内框宽 4.05 -> tiny 每行最多 14 字）
  rect((4.38, 0.15), (8.93, 6.25), radius: 0.12, fill: white, stroke: 0.85pt + accent)
  content((6.65, 5.95), anchor: "center", small(text(fill: accent)[*共享内核容器隔离栈*]))

  unit(draw, (4.63, 4.10), (6.55, 5.60),
    align(center)[*容器 A*\ #tiny[Python 3.10 \ CUDA 11.8 库 \ 独立根视图]], new: true)
  unit(draw, (6.75, 4.10), (8.68, 5.60),
    align(center)[*容器 B*\ #tiny[Python 3.12 \ CUDA 12.6 库 \ 独立根视图]], new: true)

  unit(draw, (4.63, 2.00), (8.68, 3.88),
    align(center)[*内核隔离三大支柱*\
      #tiny[`Namespaces` 隔离进程与挂载] \
      #tiny[`cgroups` 限制核数与内存额] \
      #tiny[设备透传 `/dev` 加速卡句柄]],
    bg: accent.lighten(91%), c: accent, w: 0.9pt)

  unit(draw, (4.63, 0.40), (8.68, 1.75),
    align(center)[*共享宿主机 Linux 内核*\
      #tiny[亚秒级拉起容器进程 \ 原生指令直跑零模拟损耗]],
    bg: okc.lighten(90%), c: okc)

  // 右栏：OverlayFS 分层写时复制（宽 5.00，内框宽 4.50 -> tiny 每行最多 16 字）
  rect((9.20, 0.15), (14.20, 6.25), radius: 0.12, fill: grey.lighten(60%), stroke: 0.8pt + accent)
  content((11.70, 5.95), anchor: "center", small(text(fill: accent)[*OverlayFS 分层写时复制*]))

  unit(draw, (9.45, 4.55), (13.95, 5.60),
    align(center)[*`MergedDir` 统一视图*\
      #tiny[自顶向下查找并屏蔽已删项]],
    bg: okc.lighten(90%), c: okc)

  unit(draw, (9.45, 2.75), (13.95, 4.25),
    align(center)[*`UpperDir` 容器可写层*\
      #tiny[改底层文件触发写时复制上拷] \
      #tiny[删底层文件写 `Whiteout` 标记]],
    new: true, w: 0.9pt)

  unit(draw, (9.45, 0.40), (13.95, 2.45),
    align(center)[*`LowerDir` 只读镜像层*\
      #tiny[层 2 锁定编译器与计算依赖包] \
      #tiny[层 1 基础发行版工具与标准库] \
      #tiny[内容不可变，多容器零重复共享]],
    new: false)

  line((11.70, 4.25), (11.70, 4.55), stroke: 0.85pt + okc, mark: arrow(okc))
  line((11.70, 2.45), (11.70, 2.75), stroke: 0.85pt + accent, mark: arrow(accent))
})
