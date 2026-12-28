// 8.3.5 微调、提示工程与检索增强边界对比及思维链扩展计算深度机理图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 上半部 三类任务与知识对齐路径对比 (y: 4.05 .. 8.20)
  rect((0.0, 4.05), (14.2, 8.20), radius: 0.12, fill: soft, stroke: 0.75pt + ink)
  content((7.10, 7.88), anchor: "center", text(weight: "bold", fill: ink, [冻结权重激活对齐、外部知识检索与参数梯度更新的系统边界]))

  unit(draw, (0.25, 4.30), (4.55, 7.52), bg: white, c: purp, [
    #small[*监督微调与偏好对齐*]\
    #tiny[（离线反向传播更新权重 $Delta theta$）]\
    #v(0.08cm)
    #tiny[更新延迟 数小时至数天重训\ 算力开销 高显存梯度优化成本\ 事实溯源 隐式参数记忆难引出处\ 最适边界 固化领域语气、紧凑\ 格式以及内化高频基础技能]
  ])

  unit(draw, (4.85, 4.30), (9.35, 7.52), bg: accent.lighten(92%), c: accent, [
    #small[*提示工程与上下文学习*]\
    #tiny[（冻结权重 $theta$，前向激活对齐任务）]\
    #v(0.08cm)
    #tiny[更新延迟 毫秒级改模板即时生效\ 算力开销 仅占提示词元预填充\ 事实溯源 仅限窗口内少量示例\ 最适边界 定义角色边界、少样本\ 示范与配 8.2.3 文法约束输出]
  ])

  unit(draw, (9.65, 4.30), (13.95, 7.52), bg: amb.lighten(92%), c: amb, [
    #small[*检索增强生成（RAG）*]\
    #tiny[（冻结权重 $theta$，外挂动态索引库）]\
    #v(0.08cm)
    #tiny[更新延迟 秒级增量写向量倒排库\ 算力开销 毫秒级检索加精排注入\ 事实溯源 绑定文档块编号可核验\ 最适边界 高频变更私域手册、长尾\ 事实与细粒度权限隔离场景]
  ])

  // 下半部 思维链（CoT）将潜层跳变展开为显式推理词元与自洽性投票 (y: 0.0 .. 3.75)
  rect((0.0, 0.0), (14.2, 3.75), radius: 0.12, fill: soft, stroke: 0.75pt + okc)
  content((7.10, 3.42), anchor: "center", text(weight: "bold", fill: okc, [思维链（CoT）用额外自回归解码步换取有效计算深度与自洽性（Self-Consistency）投票]))

  unit(draw, (0.25, 1.85), (3.80, 3.05), bg: warn.lighten(92%), c: warn, [
    #small[*直接回答模式*]\
    #tiny[问题经固定 $L$ 层一次前向\ 强行一步跳至答案易越算力上限]
  ])

  unit(draw, (0.25, 0.25), (3.80, 1.60), bg: okc.lighten(92%), c: okc, [
    #small[*思维链显式展开*]\
    #tiny[吐出推理词元 $z_1, dots, z_m$\ 每步走 $L$ 层将深度扩至 $m L$]
  ])

  line((3.80, 0.92), (4.30, 2.55), stroke: 0.75pt + okc, mark: arrow(okc))
  line((3.80, 0.92), (4.30, 1.65), stroke: 0.75pt + okc, mark: arrow(okc))
  line((3.80, 0.92), (4.30, 0.75), stroke: 0.75pt + okc, mark: arrow(okc))

  unit(draw, (4.30, 2.20), (9.90, 2.95), bg: white, c: okc, [
    #tiny[采样路径 1（$T > 0$） 拆吞吐公式 $->$ 算批大小 $->$ 结论 `64 GiB`]
  ])
  unit(draw, (4.30, 1.28), (9.90, 2.03), bg: white, c: okc, [
    #tiny[采样路径 2（$T > 0$） 算单层键值 $->$ 乘总层数 $->$ 结论 `64 GiB`]
  ])
  unit(draw, (4.30, 0.35), (9.90, 1.10), bg: warn.lighten(94%), c: warn, [
    #tiny[采样路径 3（$T > 0$） 漏乘双字节系数致中途算错 $->$ 结论 `32 GiB`]
  ])

  line((9.90, 2.57), (10.45, 1.85), stroke: 0.75pt + okc, mark: arrow(okc))
  line((9.90, 1.65), (10.45, 1.65), stroke: 0.75pt + okc, mark: arrow(okc))
  line((9.90, 0.72), (10.45, 1.45), stroke: 0.75pt + warn, mark: arrow(warn))

  unit(draw, (10.45, 0.45), (13.95, 2.85), bg: accent.lighten(90%), c: accent, [
    #small[*边缘化推理路径投票*]\
    #tiny[按最终答案聚合并多数表决\ 选出多路独立推导汇聚解\ 配 JSON 文法约束吐出 `64 GiB`]
  ])
})
