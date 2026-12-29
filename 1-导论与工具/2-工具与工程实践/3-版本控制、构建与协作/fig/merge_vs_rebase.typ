// 三路合并共同祖先比较与变基线性重放拓扑变换对比
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左面板 三路合并
  rect((0.0, 0.25), (8.0, 5.75), radius: 0.14, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((4.0, 5.38), anchor: "center", small(text(fill: accent)[*三路合并（`git merge`）生成双亲节点*]))

  unit(draw, (0.4, 2.40), (2.4, 3.65),
    small[*`c1`*\ 公共祖先], bg: grey, c: ink)
  unit(draw, (3.1, 3.65), (5.2, 4.85),
    small[*`c2`*\ 主干改动], bg: white, c: ink)
  unit(draw, (3.1, 1.15), (5.2, 2.35),
    small[*`f1`*\ 特性改动], bg: white, c: accent)
  unit(draw, (5.8, 2.35), (7.7, 3.70),
    small[*`M`*\ 双亲合并], new: true)

  line((3.1, 4.25), (2.4, 3.35), stroke: 0.8pt + ink, mark: arrow(ink))
  line((3.1, 1.75), (2.4, 2.70), stroke: 0.8pt + accent, mark: arrow(accent))
  line((5.8, 3.30), (5.2, 4.15), stroke: 0.85pt + accent, mark: arrow(accent))
  line((5.8, 2.75), (5.2, 1.85), stroke: 0.85pt + accent, mark: arrow(accent))

  content((4.0, 0.65), anchor: "center", tiny[比对 `c1` 自动采纳单侧改动，仅拦截同处异向冲突])

  // 右面板 变基线性重放
  rect((8.5, 0.25), (16.5, 5.75), radius: 0.14, stroke: 0.85pt + bad, fill: grey.lighten(45%))
  content((12.5, 5.38), anchor: "center", small(text(fill: bad)[*变基重放（`git rebase`）重建单线历史*]))

  unit(draw, (8.9, 3.30), (10.9, 4.55),
    small[*`c1`*\ 原分叉点], bg: grey, c: ink)
  unit(draw, (11.5, 3.30), (13.6, 4.55),
    small[*`c2`*\ 新基底], bg: white, c: ink)
  unit(draw, (14.2, 3.30), (16.2, 4.55),
    small[*`f1'`*\ 重算哈希], bg: bad.lighten(90%), c: bad)

  unit(draw, (10.8, 1.25), (14.6, 2.35),
    tiny[旧 `f1` 失去分支引用待回收], bg: white, c: grey.darken(35%))

  line((11.5, 3.92), (10.9, 3.92), stroke: 0.8pt + ink, mark: arrow(ink))
  line((14.2, 3.92), (13.6, 3.92), stroke: 0.85pt + bad, mark: arrow(bad))
  line((10.8, 1.80), (10.1, 3.30), stroke: (paint: grey.darken(35%), thickness: 0.75pt, dash: "dashed"), mark: arrow(grey.darken(35%)))

  content((12.5, 0.65), anchor: "center", tiny[仅整理私有分支，严禁变基公共共享分支])
})
