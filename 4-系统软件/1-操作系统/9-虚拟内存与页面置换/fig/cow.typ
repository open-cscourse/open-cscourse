// 第 1 步：写时复制走的是主干里“权限不足”那一条。蓝色是这一步新加的分支与新产生的页框。
// 表项状态与缺页次数由 ../code/v1.c 在本机测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let w = 2.1
  let g = 0.38
  let step(i) = i * (w + g)
  backbone(draw, hi: (1, 3, 4), y: 3.3)

  unit(draw, (5.6, 2.25), (11.4, 2.95),
    small[权限不足，可是区间允许写，而且表项上打着写时复制的标记：这不是违规，是陷阱],
    new: true)
  line((step(3) + w / 2, 3.3), (step(3) + w / 2, 2.95), stroke: 1pt + accent, mark: arrow(accent))

  // 写之前：父子两个表项指着同一个页框，两边都是只读
  content((2.9, 1.85), anchor: "south", small[子进程写之前])
  unit(draw, (0.2, 1.1), (2.3, 1.7), small[父进程的表项　只读])
  unit(draw, (0.2, 0.3), (2.3, 0.9), small[子进程的表项　只读])
  unit(draw, (3.5, 0.7), (5.6, 1.3), small[同一个页框])
  line((2.3, 1.4), (3.5, 1.1), stroke: 0.9pt + ink, mark: arrow(ink))
  line((2.3, 0.6), (3.5, 0.9), stroke: 0.9pt + ink, mark: arrow(ink))

  line((6.0, 1.0), (7.5, 1.0), stroke: 1.2pt + accent, mark: arrow(accent))
  content((6.75, 1.1), anchor: "south", tiny(text(fill: accent)[子进程写一个字节]))

  // 写之后：只有被写的那一个页框被复制，父进程手里的内容一个字节也没动
  content((11.0, 1.85), anchor: "south", small[写之后])
  unit(draw, (7.9, 1.1), (10.0, 1.7), small[父进程的表项　可写])
  unit(draw, (7.9, 0.3), (10.0, 0.9), small[子进程的表项　可写], new: true)
  unit(draw, (11.2, 1.1), (13.3, 1.7), small[原来的页框])
  unit(draw, (11.2, 0.3), (13.3, 0.9), small[新复制的页框], new: true)
  line((10.0, 1.4), (11.2, 1.4), stroke: 0.9pt + ink, mark: arrow(ink))
  line((10.0, 0.6), (11.2, 0.6), stroke: 0.9pt + accent, mark: arrow(accent))
})
