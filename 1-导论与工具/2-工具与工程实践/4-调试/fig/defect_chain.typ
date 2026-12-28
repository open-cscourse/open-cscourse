// 1.2.4 缺陷—状态污染—外部失效三阶段因果链与二分观测收缩示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.12

  // 上半部分：三阶段因果演化链
  content((0, 6.12), anchor: "west", small(text(fill: ink)[*（a）运行期故障演化的三阶段因果链（时空传播距离造成表象远离根因）*]))

  unit(draw, (0, 4.08), (3.90, 5.75),
    align(center)[*1. 静态缺陷（Defect）*\
      #v(2pt)
      #tiny[潜伏在源码中的错误逻辑 \ 如循环上界多写一拍 `<= n` \ 执行至 $t_1$ 时被首次触发]],
    bg: warn.lighten(90%), c: warn, w: 0.85pt)

  line((3.92, 4.91), (4.98, 4.91), stroke: 0.85pt + warn, mark: arrow(warn))
  content((4.45, 5.18), anchor: "center", tiny(text(fill: warn)[触发]))

  unit(draw, (5.00, 4.08), (9.20, 5.75),
    align(center)[*2. 状态污染（Infection）*\
      #v(2pt)
      #tiny[运行期内部寄存器或内存失真 \ 脏指针沿数据流静默扩散 \ $t_1$ 至 $t_(n-1)$ 期间无外部报错]],
    bg: rgb("#FFF3BF"), c: rgb("#E67700"), w: 0.85pt)

  line((9.22, 4.91), (10.28, 4.91), stroke: 0.85pt + warn, mark: arrow(warn))
  content((9.75, 5.18), anchor: "center", tiny(text(fill: warn)[暴露]))

  unit(draw, (10.30, 4.08), (W, 5.75),
    align(center)[*3. 外部失效（Failure）*\
      #v(2pt)
      #tiny[$t_n$ 时刻外部可观测异常 \ 进程触发段错误信号崩溃 \ 或输出张量数值出现偏离]],
    bg: warn.lighten(86%), c: warn, w: 0.9pt)

  // 下半部分：执行时间轴上的二分不变量收缩
  content((0, 3.60), anchor: "west", small(text(fill: accent)[*（b）沿执行轨迹二分检验状态不变量，以 $O(log N)$ 次观测锁定首次污染跃迁点*]))

  // 时间轴节点 S0 .. S7
  let y_node = 2.55
  let bw = 1.48
  let gap = 0.33
  let nodes = (
    (0, [$S_0$ 起点], [状态干净], ok_col),
    (1, [$S_1$ 正常], [状态干净], ok_col),
    (2, [$S_2$ 正常], [状态干净], ok_col),
    (3, [$S_3$ 跃迁前], [最后干净], ok_col),
    (4, [$S_4$ 首染点], [首次污染], warn),
    (5, [$S_5$ 扩散], [已受污染], warn),
    (6, [$S_6$ 扩散], [已受污染], warn),
    (7, [$S_7$ 崩溃], [外部失效], warn),
  )

  for (idx, title, st, col) in nodes {
    let x0 = idx * (bw + gap)
    let is_target = (idx == 4)
    unit(draw, (x0, y_node - 0.52), (x0 + bw, y_node + 0.52),
      align(center)[#tiny[*#title* \ #text(fill: col)[#st]]],
      bg: if idx < 4 { ok_col.lighten(90%) } else if is_target { warn.lighten(82%) } else { warn.lighten(93%) },
      c: col, w: if is_target { 1.2pt } else { 0.75pt })
    if idx < 7 {
      line((x0 + bw + 0.02, y_node), (x0 + bw + gap - 0.02, y_node),
        stroke: 0.75pt + ink, mark: arrow(ink))
    }
  }

  // 三轮二分探测标注框
  let cx(idx) = idx * (bw + gap) + bw / 2

  // 第 1 探：中点 S3 干净 -> 指向左框中心 2.27
  line((cx(3), 2.00), (2.27, 1.45), stroke: 0.8pt + ok_col, mark: arrow(ok_col))
  // 第 2 探：右半中点 S5 已污染 -> 指向中框中心 7.10
  line((cx(5), 2.00), (7.10, 1.45), stroke: 0.8pt + warn, mark: arrow(warn))
  // 第 3 探：区间中点 S4 已污染 -> 指向右框中心 11.88
  line((cx(4), 2.00), (11.88, 1.45), stroke: 0.95pt + accent, mark: arrow(accent))

  unit(draw, (0, 0.12), (4.55, 1.42),
    align(center)[#tiny[*第 1 次探测中点 $S_3$* \ 不变量成立，排除前半区间 \ 将搜索上推至 $[S_3, S_7]$]],
    bg: ok_col.lighten(93%), c: ok_col, w: 0.8pt)

  unit(draw, (4.82, 0.12), (9.38, 1.42),
    align(center)[#tiny[*第 2 次探测中点 $S_5$* \ 不变量破损，排除后半区间 \ 将污染边界夹逼至 $[S_3, S_5]$]],
    bg: warn.lighten(93%), c: warn, w: 0.8pt)

  unit(draw, (9.65, 0.12), (W, 1.42),
    align(center)[#tiny[*第 3 次探测中点 $S_4$（锁定根因）* \ 确认 $S_3$ 干净且 $S_4$ 失真 \ 精确锁定 $S_3 -> S_4$ 的缺陷语句]],
    new: true, w: 0.95pt)
})
