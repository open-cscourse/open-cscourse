// 1.2.2 共享内核容器隔离支柱与 OverlayFS 分层写时复制机理
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.2), (8.4, 6.0), radius: 0.14, fill: white, stroke: 0.85pt + accent)
  content((4.2, 5.58), anchor: "center", small(text(fill: accent)[*共享内核容器隔离栈*]))

  unit(draw, (0.3, 3.7), (4.05, 5.1),
    align(center)[*项目容器 A*\
      #tiny[GCC 11 / CUDA 11.8]],
    new: true)

  unit(draw, (4.35, 3.7), (8.1, 5.1),
    align(center)[*项目容器 B*\
      #tiny[GCC 13 / CUDA 12.6]],
    new: true)

  unit(draw, (0.3, 1.95), (8.1, 3.35),
    align(center)[*内核隔离与透传支柱*\
      #tiny[命名空间隔离视图，控制组限制配额] \
      #tiny[透传 `/dev/nvidia*` 加速卡句柄]],
    bg: accent.lighten(91%), c: accent)

  unit(draw, (0.3, 0.45), (8.1, 1.65),
    align(center)[*共享宿主机 Linux 内核*\
      #tiny[免虚拟硬件模拟，亚秒级启动进程]],
    bg: okc.lighten(90%), c: okc)

  rect((9.0, 0.2), (17.6, 6.0), radius: 0.14, fill: grey, stroke: 0.8pt + ink)
  content((13.3, 5.58), anchor: "center", small[*OverlayFS 分层挂载*])

  unit(draw, (9.3, 4.15), (17.3, 5.15),
    align(center)[*`MergedDir` 统一视图*\
      #tiny[自顶向下返回首个命中项]],
    bg: okc.lighten(90%), c: okc)

  unit(draw, (9.3, 2.35), (17.3, 3.75),
    align(center)[*`UpperDir` 容器可写层*\
      #tiny[修改触发写时复制，删除写白障标记]],
    new: true, w: 0.9pt)

  unit(draw, (9.3, 0.45), (17.3, 1.95),
    align(center)[*`LowerDir` 只读镜像层*\
      #tiny[固化工具链，多容器零重复共享]],
    new: false)

  line((13.3, 3.75), (13.3, 4.15), stroke: 0.85pt + okc, mark: arrow(okc))
  line((13.3, 1.95), (13.3, 2.35), stroke: 0.85pt + accent, mark: arrow(accent))
})
