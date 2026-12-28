// 搜索式图超优化的双阶段等价验证（TASO）与部分等价自动校正（PET）示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.08

  // 上半区 TASO 规则自动生成与代价引导搜索闭环
  rect((0, 3.12), (W, 5.88), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((W / 2, 5.56), anchor: "center", text(fill: accent)[*严格等价图超优化（TASO 规则自动生成与回溯搜索流水线）*])

  let bw = 3.19
  let gap = 0.27
  let x0 = 0.25
  let steps = (
    (0, [*1. 候选子图枚举*], [输入基础算子规范\ 枚举有界规模内全部\ 合法张量子图结构], white, ink),
    (1, [*2. 随机指纹快筛*], [注入小尺寸随机输入\ 按输出哈希分桶归类\ 毫秒筛除绝大多数伪对], accent.lighten(90%), accent),
    (2, [*3. SMT 形式证明*], [基于算子一阶公理\ 定理证明器严格核验\ 任意合法维度恒成立], accent.lighten(90%), accent),
    (3, [*4. 代价回溯搜索*], [验证规则库改写目标图\ 实测硬件耗时打分\ 有界回退跳出局部最优], white, accent),
  )

  for (idx, title, body, bg_c, st_c) in steps {
    let xl = x0 + idx * (bw + gap)
    unit(draw, (xl, 3.38), (xl + bw, 5.22),
      align(center)[#text(fill: st_c)[#title] \ #v(3pt) #tiny(body)],
      bg: bg_c, c: st_c, w: 0.8pt)
    if idx < 3 {
      line((xl + bw + 0.03, 4.30), (xl + bw + gap - 0.03, 4.30), stroke: 0.85pt + accent, mark: arrow(accent))
    }
  }

  // 下半区 PET 部分等价变换与自动校正算子合成
  rect((0, 0.52), (W, 2.84), radius: 0.12, stroke: 0.85pt + warn, fill: warn.lighten(96%))
  content((W / 2, 2.54), anchor: "center", text(fill: warn)[*部分等价图超优化（PET 局部不等价松弛与自动校正机制）*])

  unit(draw, (0.24, 0.74), (4.38, 2.26),
    tiny[*严格等价的搜索盲区*\ 异形分支或不同步幅算子\ 因边界不等被严格证明拒绝\ 错失高吞吐批量合并机会],
    bg: white, c: warn, w: 0.75pt)

  line((4.41, 1.50), (4.86, 1.50), stroke: 0.85pt + warn, mark: arrow(warn))

  unit(draw, (4.89, 0.74), (9.20, 2.26),
    tiny[*局部部分等价合并变换*\ 仅要求有效下标子域等价\ 零散算子打包为批量张量运算\ 符号下标映射追踪有效区域],
    bg: warn.lighten(90%), c: warn, w: 0.8pt)

  line((9.23, 1.50), (9.68, 1.50), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (9.71, 0.74), (13.84, 2.26),
    tiny[*自动合成轻量校正算子*\ 插入切片、掩码或边界补偿\ 恢复端到端严格数学等价\ 代价模型确认净收益为正],
    new: true, w: 0.8pt)

  content((W / 2, 0.17), anchor: "center",
    small[从手工规则走向枚举加形式证明，再拓展至局部松弛加自动校正，体现了等价性强度与自动搜索双轴的演进])
})
