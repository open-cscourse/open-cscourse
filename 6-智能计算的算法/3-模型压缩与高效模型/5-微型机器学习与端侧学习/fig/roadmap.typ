// 6.3.5 微型机器学习与端侧学习逻辑结构导图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 顶部核心矛盾横幅
  unit(draw, (0.15, 5.10), (13.85, 6.18),
    [*物联网微控制器极端资源高墙与端侧本地自适应诉求* \
     #tiny[无操作系统与无片外 DRAM，数百 KB 片上读写 SRAM 与 1 至 2 MB 只读 Flash，隐私数据不出端]],
    bg: accent.lighten(92%), c: accent, w: 0.9pt)

  // 第一部分
  rect((0.15, 0.15), (4.45, 4.62), radius: 0.12, fill: grey.lighten(45%), stroke: 0.8pt + ink.lighten(35%))
  content((2.30, 4.30), [*1. 微型机器学习推理*])
  unit(draw, (0.35, 2.90), (4.25, 3.98),
    tiny[*非对称存储硬边界* \ Flash 只读存放量化权重 \ SRAM 独享读写中间激活])
  unit(draw, (0.35, 1.62), (4.25, 2.70),
    tiny[*算法与引擎联合设计* \ TinyNAS 定制紧凑子网 \ TinyEngine 免解释器调度], new: true)
  unit(draw, (0.35, 0.34), (4.25, 1.42),
    tiny[*分块局部推理削峰* \ 打破浅层逐层全图屏障 \ 逐小块推进压低内存尖峰], new: true)

  // 第二部分
  rect((4.85, 0.15), (9.15, 4.62), radius: 0.12, fill: grey.lighten(45%), stroke: 0.8pt + ink.lighten(35%))
  content((7.00, 4.30), [*2. 端侧训练内存优化*])
  unit(draw, (5.05, 2.90), (8.95, 3.98),
    tiny[*反向传播激活大山* \ 求权重梯度须留前向激活 \ 训练内存较推理膨胀数倍],
    bg: warn.lighten(92%), c: warn)
  unit(draw, (5.05, 1.62), (8.95, 2.70),
    tiny[*部分更新方案辨析* \ 仅调分类头表征受限 \ 仅调偏置与低秩仍留缓存])
  unit(draw, (5.05, 0.34), (8.95, 1.42),
    tiny[*稀疏层与稀疏通道更新* \ 浅层截断反传省门控掩码 \ 仅存关键层选中输入通道], new: true)

  // 第三部分
  rect((9.55, 0.15), (13.85, 4.62), radius: 0.12, fill: grey.lighten(45%), stroke: 0.8pt + ink.lighten(35%))
  content((11.70, 4.30), [*3. 训练引擎与持续学习*])
  unit(draw, (9.75, 2.90), (13.65, 3.98),
    tiny[*量化感知梯度缩放 QAS* \ 乘 $s_W^(-2)$ 补偿整数梯度失配 \ 免自适应二阶动量稳收敛], new: true)
  unit(draw, (9.75, 1.62), (13.65, 2.70),
    tiny[*编译期静态训练引擎* \ 主机离线生成精简反向图 \ 反传即原地更新静态装箱], new: true)
  unit(draw, (9.75, 0.34), (13.65, 1.42),
    tiny[*端侧持续学习防遗忘* \ 弹性权重固化费舍尔惩罚 \ 冻结交界潜在回放与分支],
    bg: okcol.lighten(90%), c: okcol)

  // 顶部至三栏箭头与栏间推进箭头
  line((2.30, 5.10), (2.30, 4.65), stroke: 0.85pt + accent, mark: arrow(accent))
  line((7.00, 5.10), (7.00, 4.65), stroke: 0.85pt + accent, mark: arrow(accent))
  line((11.70, 5.10), (11.70, 4.65), stroke: 0.85pt + accent, mark: arrow(accent))
  line((4.48, 2.38), (4.82, 2.38), stroke: 0.9pt + ink, mark: arrow(ink))
  line((9.18, 2.38), (9.52, 2.38), stroke: 0.9pt + ink, mark: arrow(ink))
})
