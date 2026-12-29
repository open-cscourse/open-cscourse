// 9.2.1 实证计算机科学研究闭环与同行评审五道关口核查流程图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 2.52
  let gap = 0.35
  let W = 5 * bw + 4 * gap  // 14.00 cm

  content((W / 2, 5.75), anchor: "center", small(text(fill: accent)[*上方为研究者实证设计与归因闭环，下方为建设性同行评审逐一对应的五道核验关口*]))

  let steps = (
    (0, [一、剖析与假设], [实测定位真瓶颈 \ 提出可证伪假设 \ 区分机制与堆砌], [第一关 瓶颈真伪], [优化对象占比高 \ 应用场景具代表 \ 非臆造虚假问题]),
    (1, [二、公平强基线], [对照组同等调优 \ 开启编译与多核 \ 杜绝稻草人基线], [第二关 洞见基线], [核心机理新且清 \ 对比现有最优解 \ 剔除未调虚高值]),
    (2, [三、正交消融表], [$2^k$ 因子逐级拆 \ 隔离单机制净益 \ 识别协同交互项], [第三关 适用边界], [覆盖多规模输入 \ 报告缓存溢出点 \ 诚实交代退化区]),
    (3, [四、多维代价账], [性能外核定面积 \ 热功耗与精度损 \ 评估编译复杂度], [第四关 代价闭合], [硬件开销全摊牌 \ 无隐藏预算作弊 \ 衡量跨代移植性]),
    (4, [五、方差复现包], [固定主频绑核测 \ 报告多轮置信界 \ 交付容器化脚本], [第五关 可复现性], [独立团队一键跑 \ 代码数据文档齐 \ 可在其上续推进]),
  )

  for (idx, s_title, s_body, r_title, r_body) in steps {
    let x = idx * (bw + gap)
    unit(draw, (x, 3.32), (x + bw, 5.32),
      tiny[#text(fill: accent)[*#s_title*] \ #s_body],
      new: true, w: 0.85pt)

    if idx < 4 {
      line((x + bw + 0.03, 4.32), (x + bw + gap - 0.03, 4.32), stroke: 0.8pt + accent, mark: arrow(accent))
    }

    line((x + bw / 2, 3.32), (x + bw / 2, 2.74), stroke: 0.8pt + gold, mark: arrow(gold))

    unit(draw, (x, 0.74), (x + bw, 2.70),
      tiny[#text(fill: safe)[*#r_title*] \ #r_body],
      bg: safe.lighten(92%), c: safe, w: 0.85pt)
  }

  unit(draw, (0, 0.05), (W, 0.58),
    tiny[同行评审伦理准则（具体可核查、尊重作者心血、主动回避利益冲突、鼓励报告严谨的负面实验结果）],
    bg: grey.lighten(20%), c: ink, w: 0.75pt)
})
