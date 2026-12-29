// 7.3.4 第一代参数化模板自动调优闭环（AutoTVM）
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  box_node(draw, (0.0, 3.3), (4.8, 5.5),
    small[专家参数化调度模板 \ 固定宏观骨架并暴露切分参数],
    tone: "grey")
  line((4.8, 4.4), (5.8, 4.4), stroke: 0.9pt + c_blue, mark: arrow(c_blue))

  box_node(draw, (5.8, 3.3), (11.8, 5.5),
    small[代理代价模型与并行模拟退火 \ 提取循环树特征并用 GBDT 毫秒级初筛],
    tone: "blue")
  line((11.8, 4.4), (12.8, 4.4), stroke: 0.9pt + c_blue, mark: arrow(c_blue))

  box_node(draw, (12.8, 3.3), (17.8, 5.5),
    small[目标加速卡隔离实测 \ 仅编译前 $B$ 个高分候选上卡计时],
    tone: "green")

  // 下方反馈闭环
  line((15.3, 3.3), (15.3, 1.5), (12.0, 1.5), stroke: 0.9pt + c_green, mark: arrow(c_green))
  box_node(draw, (5.8, 0.4), (12.0, 2.5),
    small[实测吞吐日志库与成对排序损失重训 \ 在线增量更新 GBDT 并收敛导出最优配置],
    tone: "green", bg: white)
  line((8.8, 2.5), (8.8, 3.3), stroke: 0.9pt + c_blue, mark: arrow(c_blue))

  box_node(draw, (0.0, 0.4), (4.8, 2.5),
    small[模板调优的结构局限 \ 新融合拓扑须人工补写模板],
    tone: "orange")
})
