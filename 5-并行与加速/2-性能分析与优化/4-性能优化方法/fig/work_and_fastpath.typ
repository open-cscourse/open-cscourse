#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.2), (8.2, 5.4), radius: 0.14, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((4.1, 4.95), anchor: "center", [减少总工作量])

  unit(draw, (0.4, 3.25), (3.6, 4.45),
    tiny[前置轻量过滤谓词\ #micro[先剔除 95% 无效项]],
    bg: white, c: accent, w: 0.8pt)
  line((3.6, 3.85), (4.6, 3.85), stroke: 0.85pt + accent, mark: arrow(accent))
  unit(draw, (4.6, 3.25), (7.8, 4.45),
    tiny[后置重型核心算子\ #micro[仅计算剩余 5% 样本]],
    bg: okcol.lighten(90%), c: okcol, w: 0.8pt)

  line((2.0, 3.25), (2.0, 2.55), stroke: 0.8pt + bad, mark: arrow(bad))
  content((2.15, 2.88), anchor: "west", micro(text(fill: bad)[短路提前退出]))

  unit(draw, (0.4, 0.65), (7.8, 2.15),
    tiny[代数恒等化简与惰性求值\ #micro[合并重复子式，写时复制与视图按需执行]],
    bg: white, c: accent, w: 0.8pt)

  rect((8.8, 0.2), (17.2, 5.4), radius: 0.14, fill: gold.lighten(95%), stroke: 0.8pt + gold)
  content((13.0, 4.95), anchor: "center", [常见情况加速（快慢路径分离）])

  unit(draw, (9.2, 2.2), (12.0, 3.5),
    tiny[入口轻量分流\ #micro[对齐与无争用检查]],
    bg: white, c: gold, w: 0.8pt)

  line((12.0, 3.15), (13.1, 3.85), stroke: 1.1pt + okcol, mark: arrow(okcol))
  unit(draw, (13.1, 3.15), (16.8, 4.45),
    tiny[常规快路径（99%）\ #micro[无分支定长向量全速执行]],
    bg: okcol.lighten(90%), c: okcol, w: 0.85pt)

  line((12.0, 2.55), (13.1, 1.55), stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"), mark: arrow(bad))
  unit(draw, (13.1, 0.85), (16.8, 2.15),
    tiny[边界慢路径（1%）\ #micro[锁竞争与非整除尾块兜底]],
    bg: white, c: bad, w: 0.75pt)
})
