// 1.2.1 抽象规格契约隔绝内部表示变迁与守护表示不变量示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 顶层 调用方模块
  unit(draw, (0.40, 4.95), (13.80, 5.82),
    align(center)[*外部调用方模块（Client）*\
      #tiny[仅依据公开接口签名与规格契约编写逻辑，严禁直接读写底层私有数组或游标字段]],
    new: false, w: 0.85pt)

  line((4.60, 4.95), (4.60, 4.35), stroke: 0.85pt + accent, mark: arrow(accent))
  content((4.45, 4.65), anchor: "east", tiny[履行前置条件])
  line((9.60, 4.35), (9.60, 4.95), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((9.75, 4.65), anchor: "west", tiny[兑现后置条件])

  // 中层 规格契约防火墙
  unit(draw, (0, 3.30), (W, 4.35),
    align(center)[*抽象规格契约防火墙（Specification Contract，确立表示独立性）*\
      #tiny[*前置条件*（入队未满、出队非空） $quad -> quad$ *后置条件*（按先进先出顺序更新抽象序列并返回元素）]],
    new: true, w: 1.0pt)

  line((3.45, 3.30), (3.45, 2.75), stroke: 0.8pt + ink, mark: arrow(ink))
  line((10.75, 3.30), (10.75, 2.75), stroke: 0.8pt + accent, mark: arrow(accent))
  content((7.10, 3.02), anchor: "center", tiny(text(fill: accent)[*内部表示可自由平滑演进，调用方零行代码改动*]))

  // 下左 早期实现方案
  unit(draw, (0.20, 1.42), (6.70, 2.72),
    [*内部表示甲（原型动态列表）*\
      #tiny[底层使用变长列表 `_items` 顺序存放元素\ 头部弹出耗时 $O(n)$，适合早期功能打通]],
    bg: grey.lighten(30%), c: ink, w: 0.8pt)

  // 下右 高性能实现方案
  unit(draw, (7.50, 1.42), (14.00, 2.72),
    [*内部表示乙（定长环形数组）*\
      #tiny[底层使用 `_buf` 加 `_head` 与 `_size` 游标\ 入队与出队均稳定在 $O(1)$，无内存搬移]],
    new: true, w: 0.85pt)

  line((6.75, 2.07), (7.45, 2.07), stroke: 0.85pt + accent, mark: arrow(accent))

  // 底层 表示不变量与抽象函数守护
  unit(draw, (0.20, -0.04), (14.00, 1.25),
    align(center)[*表示不变量 $I(r)$ 与 `check_rep()` 自检防线*\
      #tiny[约束合法具体状态子集（`len(_buf) == _cap`、`0 <= _head < _cap`、`0 <= _size <= _cap` 且空闲槽置 `None`）\ 严禁向外部返回可变内部引用，在公开方法出口运行自检以拦截表示暴露与状态损坏]],
    bg: okcol.lighten(91%), c: okcol, w: 0.85pt)
})
