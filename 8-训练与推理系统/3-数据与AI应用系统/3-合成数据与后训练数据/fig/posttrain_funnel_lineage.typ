// 8.3.3 后训练三阶段数据工程漏斗与全生命周期数据血缘追溯图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 顶部基座到对齐助手演进脉络条 (x: 0.0..14.2, y: 6.85..7.75)
  unit(draw, (0.0, 6.85), (14.2, 7.75), bg: soft, c: ink, [
    #small[*基座模型进入后训练（Post-Training）三阶段的数据形态演进*]\
    #tiny[预训练基座（续写词元分布） $->$ SFT 习得指令遵循与工具规范 $->$ 偏好对齐塑造价值观与风格 $->$ RLVR 激发长链严密推理]
  ])

  // 阶段 1 SFT 有监督微调数据 (x: 0.0..4.40, y: 2.20..6.48)
  rect((0.0, 2.20), (4.40, 6.48), radius: 0.12, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((2.20, 6.14), anchor: "center", text(weight: "bold", fill: accent, small[阶段一  SFT 指令遵循数据]))

  unit(draw, (0.20, 4.55), (4.20, 5.80), bg: white, c: accent, [
    #small[*样本形态 $(x, y)$ 与损失掩码*]\
    #tiny[标准多轮对话与系统提示模板\ 仅对助手回复词元计算交叉熵]
  ])
  unit(draw, (0.20, 2.40), (4.20, 4.35), bg: white, c: accent, [
    #small[*少而精质量与轨迹清洗*]\
    #tiny[`LIMA` 启示下兼顾复杂度与领域均衡\ 清洗残缺 `JSON` 参数与虚假观察\ 统一安全拒答与结构化输出规范]
  ])

  line((4.40, 4.34), (4.90, 4.34), stroke: 0.85pt + accent, mark: arrow(accent))

  // 阶段 2 人类与 AI 偏好对齐数据 (x: 4.90..9.30, y: 2.20..6.48)
  rect((4.90, 2.20), (9.30, 6.48), radius: 0.12, fill: amb.lighten(95%), stroke: 0.8pt + amb)
  content((7.10, 6.14), anchor: "center", text(weight: "bold", fill: amb, small[阶段二  人类与 AI 偏好对齐]))

  unit(draw, (5.10, 4.55), (9.10, 5.80), bg: white, c: amb, [
    #small[*成对偏好样本 $(x, y_w, y_l)$*]\
    #tiny[同一提示下优选回复对比劣选回复\ 训练奖励模型或直接偏好优化 `DPO`]
  ])
  unit(draw, (5.10, 2.40), (9.10, 4.35), bg: white, c: amb, [
    #small[*标注一致性与去偏控制*]\
    #tiny[`Cohen's Kappa` 与 `Alpha` 检验信度\ 宪法 AI 准则驱动 `RLAIF` 自动评判\ 成对长度分层配平防冗长与阿谀偏见]
  ])

  line((9.30, 4.34), (9.80, 4.34), stroke: 0.85pt + amb, mark: arrow(amb))

  // 阶段 3 RLVR 可验证奖励题库 (x: 9.80..14.20, y: 2.20..6.48)
  rect((9.80, 2.20), (14.20, 6.48), radius: 0.12, fill: okc.lighten(95%), stroke: 0.8pt + okc)
  content((12.00, 6.14), anchor: "center", text(weight: "bold", fill: okc, small[阶段三  RLVR 可验证奖励题库]))

  unit(draw, (10.00, 4.55), (14.00, 5.80), bg: white, c: okc, [
    #small[*题目加确定性核验器 $(x, V)$*]\
    #tiny[精确答案核验或沙箱隐藏单测打分\ 向 `8.1.9` 在线采样返回零一奖励]
  ])
  unit(draw, (10.00, 2.40), (14.00, 4.35), bg: white, c: okc, [
    #small[*反奖励黑客与最近发展区筛题*]\
    #tiny[剔除可猜中选择题与篡改测试漏洞\ 基座试探 $k$ 次，剔除 $hat(p)=0$ 与 $hat(p)=1$\ 保留中等难度高梯度方差可学题目]
  ])

  // 三阶段与底部数据血缘总线的挂载箭头
  line((2.20, 2.20), (2.20, 1.76), stroke: 0.75pt + purp, mark: arrow(purp))
  line((7.10, 2.20), (7.10, 1.76), stroke: 0.75pt + purp, mark: arrow(purp))
  line((12.00, 2.20), (12.00, 1.76), stroke: 0.75pt + purp, mark: arrow(purp))

  // 底部全生命周期数据血缘追踪底座 (x: 0.0..14.2, y: 0.0..1.76)
  rect((0.0, 0.0), (14.2, 1.76), radius: 0.12, fill: purp.lighten(93%), stroke: 0.85pt + purp)
  content((7.10, 1.48), anchor: "center", text(weight: "bold", fill: purp, small[全生命周期数据血缘账本与版本治理（Data Provenance & Versioning）]))

  unit(draw, (0.20, 0.18), (4.65, 1.22), bg: white, c: purp, [
    #tiny[*不可变血缘元数据字段*\ 源语料许可证与生成器权重摘要\ 提示模板哈希与沙箱验证器日志]
  ])
  unit(draw, (4.85, 0.18), (9.35, 1.22), bg: white, c: purp, [
    #tiny[*合规审计与坏例精准回滚*\ 拦截传染性非商用受限协议污染\ 按提示哈希定位并剥离问题批次]
  ])
  unit(draw, (9.55, 0.18), (14.00, 1.22), bg: white, c: purp, [
    #tiny[*评测集零泄漏防火墙*\ `N-gram` 加语义近邻双向去污核查\ 严禁 `8.3.4` 评测题改写混入训练集]
  ])
})
