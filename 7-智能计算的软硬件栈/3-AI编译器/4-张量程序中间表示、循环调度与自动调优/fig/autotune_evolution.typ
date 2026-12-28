// 7.3.4 基于人工模板的自动调优（AutoTVM）与无模板自动调度（Ansor / MetaSchedule）对比闭环图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 上泳道 (a) AutoTVM
  unit(draw, (0, 3.25), (W, 6.05), [], bg: grey.lighten(55%), c: ink, w: 0.75pt)
  content((W / 2, 5.70), anchor: "center",
    [*（a）第一代基于人工调度模板的自动调优（以 AutoTVM 为代表）*])

  let row1 = (
    ([*人工调度模板*], [专家手写骨架 \ 暴露可调参数], false),
    ([*参数搜索空间*], [百万至千万级 \ 离散参数组合], false),
    ([*代价模型退火*], [梯度树快打分 \ 模拟退火初筛], true),
    ([*目标真机实测*], [候选编译上卡 \ 隔离预热计时], true),
    ([*日志回填更新*], [真实延迟入库 \ 增量重训模型], false),
  )

  for i in range(5) {
    let sx = 0.22 + i * (2.40 + 0.44)
    let (title, desc, is_new) = row1.at(i)
    unit(draw, (sx, 3.92), (sx + 2.40, 5.36),
      align(center)[#title \ #v(3pt) #tiny(desc)],
      new: is_new, w: 0.8pt)
    if i < 4 {
      line((sx + 2.40, 4.64), (sx + 2.40 + 0.44, 4.64), stroke: 0.8pt + accent, mark: arrow(accent))
    }
  }
  let x_r1_end = 0.22 + 4 * (2.40 + 0.44) + 1.20
  let x_r1_mid = 0.22 + 2 * (2.40 + 0.44) + 1.20
  line((x_r1_end, 3.92), (x_r1_end, 3.45), (x_r1_mid, 3.45), (x_r1_mid, 3.92),
    stroke: 0.8pt + accent, mark: arrow(accent))
  content(((x_r1_end + x_r1_mid) / 2, 3.65), anchor: "center",
    tiny(text(fill: accent)[回传实测吞吐排序对以更新代理代价模型]))
  content((3.00, 3.58), anchor: "center",
    tiny(text(fill: warn)[瓶颈在于新融合子图须人工重写模板且骨架固定]))

  // 下泳道 (b) Ansor / MetaSchedule
  unit(draw, (0, 0.15), (W, 2.98), [], bg: accent.lighten(93%), c: accent, w: 0.85pt)
  content((W / 2, 2.63), anchor: "center",
    text(fill: accent)[*（b）第二代无模板自动调度与变换轨迹演化（以 Ansor 与 MetaSchedule 为代表）*])

  let row2 = (
    ([*融合子图输入*], [免除手写模板 \ 直接读取 IR 块], false),
    ([*高层草图生成*], [静态结构规则 \ 派生多级骨架], true),
    ([*随机采样标注*], [填入切分因子 \ 内联与线程轴], true),
    ([*变换轨迹演化*], [原语交叉变异 \ 代价模型过滤], true),
    ([*全局预算实测*], [优先瓶颈子图 \ 真机核验收敛], false),
  )

  for i in range(5) {
    let sx = 0.22 + i * (2.40 + 0.44)
    let (title, desc, is_new) = row2.at(i)
    unit(draw, (sx, 0.84), (sx + 2.40, 2.28),
      align(center)[#title \ #v(3pt) #tiny(desc)],
      bg: if is_new { white } else { grey.lighten(30%) },
      c: if is_new { accent } else { ink }, w: 0.8pt)
    if i < 4 {
      line((sx + 2.40, 1.56), (sx + 2.40 + 0.44, 1.56), stroke: 0.8pt + accent, mark: arrow(accent))
    }
  }
  line((x_r1_end, 0.84), (x_r1_end, 0.36), (x_r1_mid, 0.36), (x_r1_mid, 0.84),
    stroke: 0.8pt + okc, mark: arrow(okc))
  content(((x_r1_end + x_r1_mid) / 2, 0.56), anchor: "center",
    tiny(text(fill: okc)[保留优胜轨迹并同步更新任务权重与代价模型]))
  content((3.00, 0.52), anchor: "center",
    tiny(text(fill: okc)[优势在于自动覆盖任意融合拓扑与跨算子分块内联]))
})
