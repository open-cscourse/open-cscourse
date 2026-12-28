// Git 内容寻址快照对象图与三路合并、变基历史拓扑变换对照示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 左侧面板 内容寻址对象图
  rect((0, 0.62), (7.10, 6.15), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((3.55, 5.85), anchor: "center", text(fill: accent)[*内容寻址不可变对象图与轻量引用指针*])

  // 顶部指针
  unit(draw, (0.25, 4.80), (1.90, 5.52), tiny[*`HEAD`*\ 当前符号引用], bg: warn.lighten(90%), c: warn, w: 0.75pt)
  unit(draw, (2.35, 4.80), (4.35, 5.52), tiny[*`main`*\ 40 字节提交哈希], bg: warn.lighten(90%), c: warn, w: 0.75pt)
  line((1.90, 5.16), (2.35, 5.16), stroke: 0.8pt + warn, mark: arrow(warn))

  // 提交层
  unit(draw, (0.25, 3.60), (3.05, 4.46),
    tiny[*`commit c1` (`4b1e`)*\ 根树 `a80c` 无父节点], bg: white, c: ink, w: 0.75pt)
  unit(draw, (3.95, 3.60), (6.85, 4.46),
    tiny[*`commit c2` (`9f3a`)*\ 根树 `d72b` 父 `4b1e`], new: true, w: 0.8pt)
  line((3.35, 4.80), (5.10, 4.46), stroke: 0.8pt + warn, mark: arrow(warn))
  line((3.95, 4.03), (3.05, 4.03), stroke: 0.8pt + ink, mark: arrow(ink))
  content((3.50, 4.26), anchor: "center", tiny[父指针])

  // 目录树层
  unit(draw, (0.25, 2.08), (3.05, 3.18),
    tiny[*`tree t1` (`a80c`)*\ `util.c -> 11c4`\ `main.c -> 55e2`], bg: white, c: accent, w: 0.75pt)
  unit(draw, (3.95, 2.08), (6.85, 3.18),
    tiny[*`tree t2` (`d72b`)*\ `util.c -> 88a9`\ `main.c -> 55e2`], new: true, w: 0.8pt)
  line((1.65, 3.60), (1.65, 3.18), stroke: 0.75pt + accent, mark: arrow(accent))
  line((5.40, 3.60), (5.40, 3.18), stroke: 0.75pt + accent, mark: arrow(accent))

  // 数据块层
  unit(draw, (0.22, 0.82), (2.22, 1.68),
    tiny[*`blob` (`11c4`)*\ `util.c` 初版块], bg: white, c: ink, w: 0.7pt)
  unit(draw, (2.48, 0.82), (4.62, 1.68),
    tiny[*`blob` (`55e2`)*\ 未改块跨提交复用], bg: okc.lighten(90%), c: okc, w: 0.8pt)
  unit(draw, (4.88, 0.82), (6.88, 1.68),
    tiny[*`blob` (`88a9`)*\ `util.c` 新版块], new: true, w: 0.8pt)

  line((1.22, 2.08), (1.22, 1.68), stroke: 0.7pt + ink, mark: arrow(ink))
  line((2.25, 2.08), (3.25, 1.68), stroke: 0.75pt + okc, mark: arrow(okc))
  line((4.75, 2.08), (3.85, 1.68), stroke: 0.75pt + okc, mark: arrow(okc))
  line((5.88, 2.08), (5.88, 1.68), stroke: 0.75pt + accent, mark: arrow(accent))

  // 右侧面板 三路合并与变基拓扑对比
  let rx = 7.40
  rect((rx, 0.62), (W, 6.15), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(40%))
  content((rx + 3.40, 5.85), anchor: "center", text(fill: ink)[*分叉历史合入的两种有向无环图变换*])

  // 上半框 三路合并
  rect((rx + 0.22, 3.42), (W - 0.22, 5.50), radius: 0.10, stroke: 0.75pt + accent, fill: white)
  content((rx + 3.40, 5.24), anchor: "center", tiny(text(fill: accent)[*三路合并（`git merge`）生成双亲提交并保留分叉*]))

  unit(draw, (rx + 0.45, 4.02), (rx + 1.68, 4.72), tiny[*`c1`*\ 公共祖先], bg: grey, c: ink, w: 0.7pt)
  unit(draw, (rx + 2.32, 4.38), (rx + 3.60, 5.00), tiny[*`c2`*\ 主干演进], bg: white, c: ink, w: 0.7pt)
  unit(draw, (rx + 2.32, 3.55), (rx + 3.60, 4.17), tiny[*`f1`*\ 特性提交], bg: white, c: accent, w: 0.7pt)
  unit(draw, (rx + 4.30, 3.98), (rx + 6.38, 4.74), tiny[*合并提交 `M`*\ `main` 前移至此], new: true, w: 0.8pt)

  line((rx + 2.32, 4.68), (rx + 1.68, 4.46), stroke: 0.7pt + ink, mark: arrow(ink))
  line((rx + 2.32, 3.86), (rx + 1.68, 4.24), stroke: 0.7pt + accent, mark: arrow(accent))
  line((rx + 4.30, 4.52), (rx + 3.60, 4.68), stroke: 0.75pt + accent, mark: arrow(accent))
  line((rx + 4.30, 4.20), (rx + 3.60, 3.86), stroke: 0.75pt + accent, mark: arrow(accent))

  // 下半框 变基重放
  rect((rx + 0.22, 0.82), (W - 0.22, 3.18), radius: 0.10, stroke: 0.75pt + warn, fill: white)
  content((rx + 3.40, 2.92), anchor: "center", tiny(text(fill: warn)[*变基重放（`git rebase`）在新基底后重建单线历史*]))

  unit(draw, (rx + 0.45, 1.78), (rx + 1.68, 2.50), tiny[*`c1`*\ 原分叉点], bg: grey, c: ink, w: 0.7pt)
  unit(draw, (rx + 2.28, 1.78), (rx + 3.72, 2.50), tiny[*`c2`*\ 新基底 `main`], bg: white, c: ink, w: 0.7pt)
  unit(draw, (rx + 4.30, 1.78), (rx + 6.38, 2.50), tiny[*新提交 `f1'`*\ 重算哈希衔接], bg: warn.lighten(90%), c: warn, w: 0.8pt)
  unit(draw, (rx + 1.98, 0.96), (rx + 4.62, 1.54), tiny[旧 `f1` 无引用等待回收], bg: grey.lighten(20%), c: grey.darken(35%), w: 0.65pt)

  line((rx + 2.28, 2.14), (rx + 1.68, 2.14), stroke: 0.7pt + ink, mark: arrow(ink))
  line((rx + 4.30, 2.14), (rx + 3.72, 2.14), stroke: 0.8pt + warn, mark: arrow(warn))
  line((rx + 1.98, 1.25), (rx + 1.52, 1.78), stroke: (paint: grey.darken(35%), thickness: 0.65pt, dash: "dashed"), mark: arrow(grey.darken(35%)))

  content((W / 2, 0.22), anchor: "center",
    small[所有历史箭头均由子提交指向父提交，切换分支或回滚仅需改写 40 字节引用文件而无需复制整棵源码目录])
})
