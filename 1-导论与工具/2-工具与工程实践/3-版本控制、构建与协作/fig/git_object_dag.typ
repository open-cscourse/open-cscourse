// Git 内容寻址不可变哈希对象有向无环图
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 三个层级标签（左侧无框引导）
  content((1.1, 5.25), anchor: "center", small(text(fill: ink)[提交层\ `commit`]))
  content((1.1, 3.15), anchor: "center", small(text(fill: accent)[目录树\ `tree`]))
  content((1.1, 1.05), anchor: "center", small(text(fill: okc)[数据块\ `blob`]))

  // 提交层
  unit(draw, (2.4, 4.55), (8.2, 5.95),
    small[*`commit c1` (`4b1e`)*\ 根树 `a80c` 无父节点], bg: white, c: ink)
  unit(draw, (10.0, 4.55), (15.8, 5.95),
    small[*`commit c2` (`9f3a`)*\ 根树 `d72b` 父 `4b1e`], new: true)

  line((10.0, 5.25), (8.2, 5.25), stroke: 0.85pt + ink, mark: arrow(ink))
  content((9.1, 5.60), anchor: "center", tiny[父指针])

  // 目录树层
  unit(draw, (2.4, 2.35), (8.2, 3.95),
    small[*`tree t1` (`a80c`)*\ `util.c -> 11c4`\ `main.c -> 55e2`], bg: white, c: accent)
  unit(draw, (10.0, 2.35), (15.8, 3.95),
    small[*`tree t2` (`d72b`)*\ `util.c -> 88a9`\ `main.c -> 55e2`], new: true)

  line((5.3, 4.55), (5.3, 3.95), stroke: 0.85pt + accent, mark: arrow(accent))
  line((12.9, 4.55), (12.9, 3.95), stroke: 0.85pt + accent, mark: arrow(accent))

  // 数据块层
  unit(draw, (2.2, 0.35), (6.3, 1.75),
    small[*`blob` (`11c4`)*\ `util.c` 初版字节], bg: white, c: ink)
  unit(draw, (6.9, 0.35), (11.3, 1.75),
    small[*`blob` (`55e2`)*\ 未改文件跨提交共享], bg: okc.lighten(90%), c: okc)
  unit(draw, (11.9, 0.35), (16.0, 1.75),
    small[*`blob` (`88a9`)*\ `util.c` 修改后字节], new: true)

  line((4.2, 2.35), (4.2, 1.75), stroke: 0.8pt + ink, mark: arrow(ink))
  line((6.6, 2.35), (8.5, 1.75), stroke: 0.85pt + okc, mark: arrow(okc))
  line((11.6, 2.35), (9.7, 1.75), stroke: 0.85pt + okc, mark: arrow(okc))
  line((14.0, 2.35), (14.0, 1.75), stroke: 0.85pt + accent, mark: arrow(accent))
})
