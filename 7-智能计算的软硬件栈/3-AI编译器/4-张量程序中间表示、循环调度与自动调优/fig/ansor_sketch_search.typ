// 7.3.4 第二代无模板草图演化调度与整网预算分配（Ansor / MetaSchedule）
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  box_node(draw, (0.0, 3.3), (4.8, 5.5),
    small[任意融合子图 TensorIR \ 免除人工模板直接读取块契约],
    tone: "grey")
  line((4.8, 4.4), (5.7, 4.4), stroke: 0.9pt + c_blue, mark: arrow(c_blue))

  box_node(draw, (5.7, 3.3), (11.6, 5.5),
    small[静态规则派生高层草图 \ 生成 `SSRSRS` 多级分块与共享内存骨架],
    tone: "blue")
  line((11.6, 4.4), (12.5, 4.4), stroke: 0.9pt + c_blue, mark: arrow(c_blue))

  box_node(draw, (12.5, 3.3), (17.8, 5.5),
    small[随机采样标注与轨迹进化 \ 交叉变异切分因子与跨块内联位置],
    tone: "blue", bg: white)

  line((15.15, 3.3), (15.15, 2.5), stroke: 0.9pt + c_green, mark: arrow(c_green))

  box_node(draw, (11.5, 0.4), (17.8, 2.5),
    small[按整网延迟梯度分配真机测速配额 \ 优先倾斜给高频瓶颈子图并更新模型],
    tone: "green")

  line((11.5, 1.45), (10.4, 1.45), stroke: 0.9pt + c_green, mark: arrow(c_green))

  box_node(draw, (4.2, 0.4), (10.4, 2.5),
    small[动态形状分桶与符号调度表 \ 按推理批大小区间分派特化核函数],
    tone: "orange", bg: white)

  line((8.65, 2.5), (8.65, 3.3), stroke: 0.85pt + c_blue, mark: arrow(c_blue))
})
