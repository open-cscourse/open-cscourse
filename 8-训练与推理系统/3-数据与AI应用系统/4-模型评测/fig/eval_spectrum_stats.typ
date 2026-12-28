// 8.3.4 评测任务谱系与配对统计显著性检验机理图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 上半部标题条 任务开放度递增谱系
  unit(draw, (0.0, 7.65), (14.2, 8.30), bg: accent.lighten(90%), c: accent, [
    #small[*评测任务谱系*（从左至右任务开放度与贴近真实体验程度递增，确定性自动验证难度同步递增）]
  ])

  // 谱系三张卡片 (y: 4.80..7.42)
  unit(draw, (0.0, 4.80), (4.48, 7.42), bg: white, c: accent, [
    #small[*1. 概率与封闭多选基准*]\
    #tiny[压缩归一化每字节比特数 `BPB`\ 消除异构分词器词表大小假象\ 对数似然打分对比自由生成抽取\ 依赖统一评测框架锁定提示协议]
  ])
  line((4.48, 6.11), (4.86, 6.11), stroke: 0.85pt + ink, mark: arrow(ink))

  unit(draw, (4.86, 4.80), (9.34, 7.42), bg: white, c: amb, [
    #small[*2. 可验证推理与代码基准*]\
    #tiny[隔离沙箱单元测试与符号恒等核验\ 温度采样无偏 `pass@k` 组合估计\ 按题目发布时间戳滚动动态更新\ 抵御预训练泄漏与古德哈特刷榜]
  ])
  line((9.34, 6.11), (9.72, 6.11), stroke: 0.85pt + ink, mark: arrow(ink))

  unit(draw, (9.72, 4.80), (14.20, 7.42), bg: white, c: purp, [
    #small[*3. 开放生成竞技场与裁判*]\
    #tiny[无唯一标准答案的问答与创意写作\ 双盲成对人类投票拟合 `BT` 等级分\ 自动裁判双向交换与长度控制校正\ 定期抽取人工专家金标集对齐锚定]
  ])

  // 上下衔接箭头
  line((7.10, 4.80), (7.10, 4.35), stroke: 0.85pt + ink, mark: arrow(ink))

  // 下半部 有限题库抽样误差与配对麦克尼马尔方差削减 (y: 0.0..4.35)
  rect((0.0, 0.0), (14.2, 4.35), radius: 0.12, fill: soft, stroke: 0.8pt + ink)
  content((7.10, 4.00), anchor: "center", text(weight: "bold", fill: ink, [有限基准抽样误差界与配对麦克尼马尔（Paired McNemar）方差削减机理（以 N = 2500 题为例）]))

  // 左框 独立二项标准误下的宽置信区间重叠 (x: 0.24..6.45, y: 0.24..3.64)
  rect((0.24, 0.24), (6.45, 3.64), radius: 0.10, fill: white, stroke: 0.75pt + warn)
  content((3.34, 3.30), anchor: "center", small(text(weight: "bold", fill: warn, [独立比例比较（未配对误差条高度重叠）])))

  // 绘制模型 A 与 B 的 95% 置信区间示意线
  content((1.18, 2.58), anchor: "center", tiny[模型 A `75.0%`])
  line((2.35, 2.58), (4.75, 2.58), stroke: 1.5pt + ink)
  line((2.35, 2.44), (2.35, 2.72), stroke: 1.1pt + ink)
  line((4.75, 2.44), (4.75, 2.72), stroke: 1.1pt + ink)
  circle((3.55, 2.58), radius: 0.08, fill: ink, stroke: none)

  content((1.18, 1.86), anchor: "center", tiny[模型 B `76.2%`])
  line((2.82, 1.86), (5.18, 1.86), stroke: 1.5pt + accent)
  line((2.82, 1.72), (2.82, 2.00), stroke: 1.1pt + accent)
  line((5.18, 1.72), (5.18, 2.00), stroke: 1.1pt + accent)
  circle((4.00, 1.86), radius: 0.08, fill: accent, stroke: none)

  content((3.34, 0.85), anchor: "center", box(width: 5.9cm, align(center, tiny[
    独立差值标准误 $"SE"_"ind" = 1.21%$，高于实测差值 $+1.20%$\
    共性题目引入抽样噪声，误判为无显著差异（$p = 0.32$）
  ])))

  // 中间转换箭头
  line((6.45, 1.94), (7.02, 1.94), stroke: 0.9pt + okc, mark: arrow(okc))

  // 右框 逐题配对 2x2 列联表剥离共性方差 (x: 7.02..13.96, y: 0.24..3.64)
  rect((7.02, 0.24), (13.96, 3.64), radius: 0.10, fill: white, stroke: 0.75pt + okc)
  content((10.49, 3.30), anchor: "center", small(text(weight: "bold", fill: okc, [逐题配对列联表（剥离同对同错共性方差）])))

  // 2x2 配对矩阵单元
  unit(draw, (7.24, 2.34), (10.38, 2.94), bg: grey, c: ink.lighten(40%), [
    #tiny[两模型同对 $n_(11) = 1860$]
  ])
  unit(draw, (10.56, 2.34), (13.74, 2.94), bg: warn.lighten(90%), c: warn, [
    #tiny[*仅 A 答对* $n_(10) = 15$]
  ])
  unit(draw, (7.24, 1.56), (10.38, 2.16), bg: okc.lighten(88%), c: okc, [
    #tiny[*仅 B 答对* $n_(01) = 45$]
  ])
  unit(draw, (10.56, 1.56), (13.74, 2.16), bg: grey, c: ink.lighten(40%), [
    #tiny[两模型同错 $n_(00) = 580$]
  ])

  content((10.49, 0.85), anchor: "center", box(width: 6.6cm, align(center, tiny[
    仅看 `60` 道分歧题，配对标准误 $"SE"_"pair" = 0.31%$（缩减近四倍）\
    麦克尼马尔统计量 $chi^2 = 14.02$，$p = 0.00018$ 确认真实增益
  ])))
})
