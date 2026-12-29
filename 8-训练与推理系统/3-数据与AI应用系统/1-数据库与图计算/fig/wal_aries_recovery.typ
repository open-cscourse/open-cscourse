#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 顶部：磁盘顺序 WAL 时间轴
  rect((0.0, 4.9), (17.2, 7.3), radius: 0.16, fill: gray-f, stroke: 0.8pt + gray-s)
  content((8.6, 6.8), title-txt(blue-s)[磁盘顺序预写式日志（WAL）时间轴])

  rbox(draw, (0.35, 5.2), (3.45, 6.3), [LSN 10\ T1 改 P1], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (3.75, 5.2), (7.15, 6.3), [LSN 20  T2 改 P2\ 脏页提前落盘], fill: orange-f, stroke-col: orange-s)
  rbox(draw, (7.45, 5.2), (10.55, 6.3), [LSN 30\ 模糊检查点], fill: white, stroke-col: gray-s)
  rbox(draw, (10.85, 5.2), (14.15, 6.3), [LSN 40  T1 提交\ 免刷 P1 数据页], fill: green-f, stroke-col: green-s)
  rbox(draw, (14.45, 5.2), (16.85, 6.3), [突然断电\ 内存清空], fill: red-f, stroke-col: red-s)

  // 底部：ARIES 三阶段崩溃恢复
  rbox(draw, (0.0, 3.35), (3.6, 4.4), [1. 分析阶段], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (7.45, 3.35), (15.6, 4.4), [自检查点正向扫描，定出已提交 T1 与未提交 T2], fill: blue-f, stroke-col: blue-s)
  line((3.6, 3.88), (7.45, 3.88), stroke: 1.0pt + blue-s, mark: arr(blue-s))

  rbox(draw, (0.0, 1.7), (3.6, 2.75), [2. 重做阶段], fill: green-f, stroke-col: green-s)
  rbox(draw, (4.2, 1.7), (15.6, 2.75), [自最小 `recLSN` 正向重演历史，为 P1 补写 T1 新值], fill: green-f, stroke-col: green-s)
  line((3.6, 2.22), (4.2, 2.22), stroke: 1.0pt + green-s, mark: arr(green-s))

  rbox(draw, (0.0, 0.05), (3.6, 1.1), [3. 撤销阶段], fill: orange-f, stroke-col: orange-s)
  rbox(draw, (4.2, 0.05), (15.6, 1.1), [自日志尾逆向回滚 T2 旧值，追加 CLR 补偿日志保幂等], fill: orange-f, stroke-col: orange-s)
  line((15.6, 0.58), (16.6, 0.58), stroke: 0.9pt + orange-s)
  line((16.6, 5.2), (16.6, 0.58), stroke: (paint: orange-s, thickness: 0.9pt, dash: "dashed"))
  line((4.2, 0.58), (3.6, 0.58), stroke: 1.0pt + orange-s, mark: arr(orange-s))
})
