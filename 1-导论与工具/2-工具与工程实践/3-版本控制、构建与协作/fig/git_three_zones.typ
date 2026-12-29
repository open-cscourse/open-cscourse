// 工作区、暂存索引与本地对象库三区流转及轻量分支指针移动
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上半部分 三区状态流转
  unit(draw, (0.2, 4.15), (4.7, 5.85),
    small[*工作区*\ 磁盘源码编辑树\ `.gitignore` 过滤产物], bg: white, c: ink)

  unit(draw, (6.0, 4.15), (10.6, 5.85),
    small[*暂存索引*\ `.git/index` 清单\ 挑选单一职责改动], new: true)

  unit(draw, (11.9, 4.15), (16.5, 5.85),
    small[*本地对象库*\ `.git/objects`\ 固化不可变快照], bg: okc.lighten(90%), c: okc)

  line((4.7, 5.00), (6.0, 5.00), stroke: 0.85pt + accent, mark: arrow(accent))
  content((5.35, 5.36), anchor: "center", tiny[`git add -p`])

  line((10.6, 5.00), (11.9, 5.00), stroke: 0.85pt + okc, mark: arrow(okc))
  content((11.25, 5.36), anchor: "center", tiny[`git commit`])

  line((14.2, 4.15), (14.2, 3.68), (2.45, 3.68), (2.45, 4.15),
    stroke: (paint: ink, thickness: 0.75pt, dash: "dashed"), mark: arrow(ink))
  content((8.3, 3.36), anchor: "center", tiny[`git switch` / `restore` 检出目标快照])

  // 下半部分 轻量分支指针前移
  rect((0.2, 0.25), (16.5, 2.95), radius: 0.14, stroke: 0.8pt + accent, fill: accent.lighten(96%))
  content((8.35, 2.60), anchor: "center", small(text(fill: accent)[*新建提交仅前移 41 字节分支引用文件*]))

  unit(draw, (0.8, 0.65), (3.8, 1.90),
    small[*`c1` (`4b1e`)*\ 基线提交], bg: white, c: ink)
  unit(draw, (4.8, 0.65), (7.8, 1.90),
    small[*`c2` (`9f3a`)*\ `main` 主干], bg: white, c: ink)
  unit(draw, (8.8, 0.65), (11.9, 1.90),
    small[*`f1` (`c64d`)*\ 新提交节点], new: true)

  line((4.8, 1.28), (3.8, 1.28), stroke: 0.8pt + ink, mark: arrow(ink))
  line((8.8, 1.28), (7.8, 1.28), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (12.8, 1.40), (15.9, 2.20),
    tiny[*`HEAD -> feat`*], bg: bad.lighten(90%), c: bad)
  unit(draw, (12.8, 0.45), (15.9, 1.22),
    tiny[*`refs/heads/feat`*], bg: bad.lighten(90%), c: bad)

  line((14.35, 1.40), (14.35, 1.22), stroke: 0.8pt + bad, mark: arrow(bad))
  line((12.8, 0.84), (11.9, 1.15), stroke: 0.85pt + bad, mark: arrow(bad))
})
