// 4.3.6 GFS 控制面与数据面分离以及链式流水推送与主块租约记录追加。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左栏
  rect((0.0, 0.0), (6.70, 5.20), radius: 0.12, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((3.35, 4.90), [*GFS 控制面与 64 MiB 数据面彻底分离*])

  unit(draw, (0.30, 3.35), (2.75, 4.45),
    [#small[*GFS 客户端*]\ #tiny[缓存块位置元数据]\ #tiny[直连块服务器流读写]],
    bg: white)

  unit(draw, (3.30, 3.35), (6.45, 4.45),
    [#small[*单逻辑主节点 Master*]\ #tiny[内存驻留命名空间与映射]\ #tiny[重启靠心跳汇报重建位置]],
    bg: amb.lighten(92%), c: amb)

  unit(draw, (0.30, 0.35), (2.18, 1.65),
    [#small[*ChunkServer 1*]\ #tiny[`64 MiB` 本地文件]\ #tiny[`64 KiB` 校验和]],
    new: true)

  unit(draw, (2.41, 0.35), (4.29, 1.65),
    [#small[*ChunkServer 2*]\ #tiny[`64 MiB` 本地文件]\ #tiny[`64 KiB` 校验和]],
    new: true)

  unit(draw, (4.52, 0.35), (6.40, 1.65),
    [#small[*ChunkServer 3*]\ #tiny[`64 MiB` 本地文件]\ #tiny[`64 KiB` 校验和]],
    new: true)

  line((2.75, 4.02), (3.30, 4.02), stroke: (paint: amb, thickness: 0.85pt, dash: "dashed"), mark: arrow(amb))
  line((3.30, 3.75), (2.75, 3.75), stroke: (paint: amb, thickness: 0.85pt, dash: "dashed"), mark: arrow(amb))
  content((3.02, 4.62), [#tiny[轻量元数据查询]])

  line((1.35, 3.35), (1.24, 1.65), stroke: 1.35pt + accent, mark: arrow(accent))
  line((1.75, 3.35), (3.35, 1.65), stroke: 1.35pt + accent, mark: arrow(accent))
  content((1.95, 2.52), [#tiny[*海量数据流完全旁路 Master*]])

  line((4.88, 3.35), (5.46, 1.65), stroke: (paint: ink.lighten(30%), thickness: 0.75pt, dash: "dotted"), mark: arrow(ink.lighten(30%)))
  content((5.65, 2.52), [#tiny[心跳与租约]])

  // 右栏
  rect((7.00, 0.0), (13.90, 5.20), radius: 0.12, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((10.45, 4.90), [*拓扑链式数据推送与主块租约原子追加*])

  unit(draw, (7.25, 3.45), (9.35, 4.45),
    [#small[*并发追加客户端*]\ #tiny[仅提供记录不指偏移]],
    bg: white)

  unit(draw, (9.85, 3.45), (13.65, 4.45),
    [#small[*主块副本 Primary（持 60 秒租约）*]\ #tiny[判定块剩余空间并赋予全局追加偏移 `off`]],
    bg: okc.lighten(90%), c: okc)

  unit(draw, (7.25, 1.65), (10.15, 2.65),
    [#small[*最近从块 Secondary A*]\ #tiny[边收边向下一跳流水转发]\ #tiny[按主块指定 `off` 落盘]],
    new: true)

  unit(draw, (10.75, 1.65), (13.65, 2.65),
    [#small[*远端从块 Secondary B*]\ #tiny[接收链式数据至内存缓冲]\ #tiny[写完向主块回传确认]],
    new: true)

  unit(draw, (7.25, 0.25), (13.65, 1.05),
    [#tiny[*部分副本失败时客户端重试*将在更高偏移再次追加]\ #tiny[达成至少一次原子追加，读取端凭校验和与编号去重]],
    bg: warn.lighten(93%), c: warn, w: 0.6pt)

  // 数据链式流水线（实粗线）
  line((8.30, 3.45), (8.30, 2.65), stroke: 1.25pt + accent, mark: arrow(accent))
  line((9.30, 2.65), (11.10, 3.45), stroke: 1.25pt + accent, mark: arrow(accent))
  line((12.30, 3.45), (12.30, 2.65), stroke: 1.25pt + accent, mark: arrow(accent))
  content((8.05, 3.05), [#tiny[1. 推流]])

  // 控制与定序信号（虚线）
  line((9.35, 3.95), (9.85, 3.95), stroke: (paint: amb, thickness: 0.9pt, dash: "dashed"), mark: arrow(amb))
  line((11.35, 3.45), (9.65, 2.65), stroke: (paint: amb, thickness: 0.9pt, dash: "dashed"), mark: arrow(amb))
  line((11.85, 3.45), (11.85, 2.65), stroke: (paint: amb, thickness: 0.9pt, dash: "dashed"), mark: arrow(amb))
  content((10.45, 1.33), [#tiny[实线为最近拓扑数据流水，虚线为主块定序指令]])
})
