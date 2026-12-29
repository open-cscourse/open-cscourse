#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 3.8), (17.6, 7.3), radius: 0.14, fill: panel, stroke: 0.7pt + border)
  content((8.8, 6.85), anchor: "center", [TLV 字段编号变长编码与前后向模式演进])

  boxnode(draw, (0.35, 4.3), (3.0, 6.3),
    small[Tag `0x08`\ `(1<<3)|0`\ 字段 1 整数],
    bg: accent.lighten(92%), c: accent)
  boxnode(draw, (3.0, 4.3), (5.65, 6.3),
    small[Varint 2 B\ `0x96 0x01`\ 数值 150],
    bg: okcol.lighten(91%), c: okcol)
  boxnode(draw, (5.65, 4.3), (8.5, 6.3),
    small[Tag+Len\ `0x22 0x06`\ 新增字段 4],
    bg: accent.lighten(92%), c: accent)
  boxnode(draw, (8.5, 4.3), (11.15, 6.3),
    small[UTF-8 载荷\ `"tr-901"`\ 6 B 字节串],
    bg: okcol.lighten(91%), c: okcol)

  boxnode(draw, (11.55, 4.3), (17.3, 6.3),
    small[旧网关保留未知字段透传\ 废弃号标 `reserved` 禁复用],
    bg: white, c: bad)

  rect((0, 0), (17.6, 3.4), radius: 0.14, fill: panel, stroke: 0.7pt + border)
  content((8.8, 2.95), anchor: "center", [零拷贝扁平内存布局（FlatBuffers / Arrow 路线）])

  boxnode(draw, (0.35, 0.5), (2.85, 2.3),
    small[根偏移 4 B\ 指向主表],
    bg: accent.lighten(92%), c: accent)
  boxnode(draw, (2.85, 0.5), (5.85, 2.3),
    small[`vtable` 偏移表\ 字段相对位移],
    bg: white, c: ink)
  boxnode(draw, (5.85, 0.5), (8.65, 2.3),
    small[对齐标量区\ `150` 与 `-5`],
    bg: okcol.lighten(91%), c: okcol)
  boxnode(draw, (8.65, 0.5), (11.15, 2.3),
    small[内联字符串\ `"cny"`],
    bg: okcol.lighten(91%), c: okcol)

  boxnode(draw, (11.55, 0.5), (17.3, 2.3),
    small[免反序列化分配，按偏移直读\ 固定对齐使线上体积略微增加],
    bg: white, c: accent)
})
