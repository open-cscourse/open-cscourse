#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.0), (8.1, 6.4), radius: 0.14, fill: soft, stroke: 0.7pt + ink.lighten(50%))
  content((4.05, 5.95), title_txt[无状态 NFS 关闭至打开一致])

  box_node(draw, (0.35, 4.05), (3.85, 5.45),
    [#small[客户端 A 写缓存]\ #tiny[close() 刷脏块]],
    bg: white, c: accent)

  box_node(draw, (4.25, 4.05), (7.75, 5.45),
    [#small[客户端 B 读缓存]\ #tiny[open() 验时间戳]],
    bg: bad.lighten(93%), c: bad)

  box_node(draw, (0.55, 1.85), (7.55, 3.30),
    [#small[无状态服务端（免存会话表）]\ #tiny[文件句柄加偏移幂等请求]],
    bg: accent.lighten(91%), c: accent)

  box_node(draw, (0.95, 0.35), (7.15, 1.25),
    [#tiny[服务端磁盘（同步落盘确认）]],
    bg: grey, c: ink.lighten(25%))

  line((2.10, 4.05), (2.70, 3.30), stroke: 0.9pt + accent, mark: arrow(accent))
  line((5.40, 3.30), (6.00, 4.05), stroke: 0.9pt + bad, mark: arrow(bad))
  line((4.05, 1.85), (4.05, 1.25), stroke: 0.9pt + ink, mark: arrow(ink))

  rect((8.6, 0.0), (17.1, 6.4), radius: 0.14, fill: soft, stroke: 0.7pt + ink.lighten(50%))
  content((12.85, 5.95), title_txt[Frangipani 共享块与租约锁])

  box_node(draw, (8.90, 4.05), (11.35, 5.45),
    [#small[节点 S1]\ #tiny[缓存与日志]],
    bg: accent.lighten(91%), c: accent)

  box_node(draw, (11.62, 4.05), (14.08, 5.45),
    [#small[故障节点 S2]\ #tiny[遗留私有日志]],
    bg: bad.lighten(93%), c: bad)

  box_node(draw, (14.35, 4.05), (16.80, 5.45),
    [#small[接管节点 S3]\ #tiny[按版本重放]],
    bg: okc.lighten(91%), c: okc)

  box_node(draw, (8.90, 1.85), (16.80, 3.30),
    [#small[分布式租约读写锁服务]\ #tiny[回调刷盘失效与过期接管]],
    bg: amb.lighten(92%), c: amb)

  box_node(draw, (8.90, 0.35), (16.80, 1.25),
    [#tiny[Petal 虚拟共享块存储池]],
    bg: white, c: accent)

  line((10.12, 4.05), (10.50, 3.30), stroke: 0.85pt + amb, mark: arrow(amb))
  line((12.85, 4.05), (12.85, 3.30), stroke: 0.85pt + bad, mark: arrow(bad))
  line((15.58, 4.05), (15.20, 3.30), stroke: 0.85pt + okc, mark: arrow(okc))
  line((10.50, 1.85), (10.50, 1.25), stroke: 0.85pt + accent, mark: arrow(accent))
  line((15.20, 1.85), (15.20, 1.25), stroke: 0.85pt + okc, mark: arrow(okc))
})
