// 8.3.3 无验证多代递归模型崩溃对比外部验证拒绝采样与人类锚点混配
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // ================= 上半部 无验证闭环递归导致模型崩溃 (y: 4.55..8.55) =================
  rect((0.0, 4.55), (14.2, 8.55), radius: 0.12, fill: warn.lighten(95%), stroke: 0.8pt + warn)
  content((7.1, 8.25), anchor: "center", text(weight: "bold", fill: warn, [路径 A  无外部验证闭环自产自销引发多代模型崩溃（分布方差逐代收缩与长尾灭绝）]))

  // 三个世代分布直方图卡片，卡片宽 3.70 cm，间距 1.25 cm 容纳四字说明
  // 第 0 代 P_0 (x: 0.30..4.00, y: 4.80..7.90)
  rect((0.30, 4.80), (4.00, 7.90), radius: 0.10, fill: white, stroke: 0.75pt + ink)
  content((2.15, 7.62), anchor: "center", small[*第 0 代真实分布 $P_0$*])
  line((0.55, 5.55), (3.75, 5.55), stroke: 0.6pt + ink)
  let h0 = (0.28, 0.52, 1.15, 1.52, 0.95, 1.32, 0.85, 0.45, 0.24)
  for (i, hv) in h0.enumerate() {
    let xc = 0.79 + i * 0.34
    let col = if i <= 1 or i >= 7 { accent } else { ink.lighten(35%) }
    rect((xc - 0.11, 5.55), (xc + 0.11, 5.55 + hv), fill: col, stroke: none)
  }
  content((2.15, 5.15), anchor: "center", tiny[主峰与蓝色罕见长尾并存\ 香农熵高，尾部知识完整])

  // 箭头 0 -> 2 (x: 4.00..5.25)
  line((4.05, 6.30), (5.20, 6.30), stroke: 0.85pt + warn, mark: arrow(warn))
  content((4.625, 6.82), anchor: "center", tiny[有限采样\ 低温截断])

  // 第 2 代 P_2 (x: 5.25..8.95, y: 4.80..7.90)
  rect((5.25, 4.80), (8.95, 7.90), radius: 0.10, fill: white, stroke: 0.75pt + warn)
  content((7.10, 7.62), anchor: "center", small[*中间代合成拟合分布 $P_2$*])
  line((5.50, 5.55), (8.70, 5.55), stroke: 0.6pt + ink)
  let h2 = (0.04, 0.16, 1.28, 1.78, 0.78, 1.02, 0.38, 0.10, 0.0)
  for (i, hv) in h2.enumerate() {
    let xc = 5.74 + i * 0.34
    if hv > 0.01 {
      let col = if i <= 1 or i >= 7 { warn.lighten(35%) } else { warn.lighten(15%) }
      rect((xc - 0.11, 5.55), (xc + 0.11, 5.55 + hv), fill: col, stroke: none)
    }
  }
  content((7.10, 5.15), anchor: "center", tiny[罕见模式漏采率 $(1-p_i)^N$ 高\ 右侧尾部归零后永久不可逆])

  // 箭头 2 -> t (x: 8.95..10.20)
  line((9.00, 6.30), (10.15, 6.30), stroke: 0.85pt + warn, mark: arrow(warn))
  content((9.575, 6.82), anchor: "center", tiny[多代递归\ 误差累积])

  // 第 t 代 P_t (x: 10.20..13.90, y: 4.80..7.90)
  rect((10.20, 4.80), (13.90, 7.90), radius: 0.10, fill: white, stroke: 0.9pt + warn)
  content((12.05, 7.62), anchor: "center", small[*第 $t$ 代崩溃分布 $P_t$*])
  line((10.45, 5.55), (13.65, 5.55), stroke: 0.6pt + ink)
  let ht = (0.0, 0.0, 0.32, 1.88, 0.18, 0.08, 0.0, 0.0, 0.0)
  for (i, hv) in ht.enumerate() {
    let xc = 10.69 + i * 0.34
    if hv > 0.01 {
      rect((xc - 0.11, 5.55), (xc + 0.11, 5.55 + hv), fill: warn, stroke: none)
    }
  }
  content((12.05, 5.15), anchor: "center", tiny[坍塌为单一高频模板尖峰\ 长尾灭绝且句式高度雷同])

  // ================= 下半部 外部验证拒绝采样加真实锚点正向提纯 (y: 0.0..4.20) =================
  rect((0.0, 0.0), (14.2, 4.20), radius: 0.12, fill: okc.lighten(95%), stroke: 0.8pt + okc)
  content((7.1, 3.90), anchor: "center", text(weight: "bold", fill: okc, [路径 B  外部可靠验证器拒绝采样加真实人类锚点混配（打破自指闭环实现正向信息增益）]))

  // 步骤 1 种子题目与高温多路采样
  unit(draw, (0.30, 1.80), (3.15, 3.48), bg: white, c: accent, [
    #small[*高温多路候选采样*]\
    #tiny[对难题 $x$ 设温度 $T > 0$\ 独立采样 $k$ 条推理轨迹\ $\{y_1, y_2, dots, y_k\}$]
  ])

  line((3.15, 2.64), (3.65, 2.64), stroke: 0.85pt + accent, mark: arrow(accent))

  // 步骤 2 外部确定性验证器
  unit(draw, (3.65, 1.80), (6.95, 3.48), bg: white, c: okc, [
    #small[*外部确定性验证器过滤*]\
    #tiny[编译器加单元测试核验代码\ 符号求解或形式化证明验数学\ 有效命中率 $1 - (1 - p)^k$]
  ])

  // 向下剔除错误分支
  line((5.30, 1.80), (5.30, 1.18), stroke: 0.75pt + warn, mark: arrow(warn))
  unit(draw, (3.65, 0.22), (6.95, 1.18), bg: warn.lighten(92%), c: warn, [
    #tiny[*丢弃幻觉与编译失败样本*\ 阻断错误信号回流污染]
  ])

  // 向右保留合格样本并与人类锚点汇合
  line((6.95, 2.64), (7.55, 2.64), stroke: 0.85pt + okc, mark: arrow(okc))

  // 真实人类锚点语料框 (底部输入, 高 1.00 cm 放 2 行)
  unit(draw, (7.55, 0.22), (10.55, 1.18), bg: accent.lighten(90%), c: accent, [
    #tiny[*真实人类锚点语料 $P_"true"$*\ 保持最低配比 $alpha$ 守护长尾]
  ])
  line((9.05, 1.18), (9.05, 1.80), stroke: 0.8pt + accent, mark: arrow(accent))

  // 步骤 3 混配与多样性去重池
  unit(draw, (7.55, 1.80), (10.55, 3.48), bg: white, c: okc, [
    #small[*验证合成与锚点混配*]\
    #tiny[$(1-alpha) hat(P)_"verified" + alpha P_"true"$\ 语义去重抑制同质模板]
  ])

  line((10.55, 2.64), (11.05, 2.64), stroke: 0.85pt + okc, mark: arrow(okc))

  // 步骤 4 下一代模型稳健增益
  unit(draw, (11.05, 1.80), (13.90, 3.48), bg: okc.lighten(90%), c: okc, [
    #small[*下一代模型稳健增益*]\
    #tiny[兼顾长尾分布熵值稳定与\ 罕见难题推理准确率跃升\ 支撑迭代自我改进闭环]
  ])
})
