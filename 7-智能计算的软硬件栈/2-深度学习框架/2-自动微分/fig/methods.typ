// 四种计算机求导方法的机理与核心权衡对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 3.25
  let gap = 0.4
  let W = 4 * cw + 3 * gap  // 14.2 cm

  let items = (
    (0, [*手动求导*], [人工推导导数公式并编码],
      [精度高、运行快], [参数或结构变动时\ 难以扩展、极易出错], false, warn),
    (1, [*数值微分*], [有限差分近似求导],
      [仅需调用前向程序\ 适合小规模梯度检验], [存在截断与舍入误差\ n 个参数需跑 O(n) 遍前向], false, warn),
    (2, [*符号微分*], [对封闭表达式做代数变形],
      [可得精确解析公式\ 适合代数推导工具], [中间式重复展开致表达式膨胀\ 难处理循环与条件分支], false, warn),
    (3, [*自动微分（目标）*], [计算图拆解、局部规则与数值复用],
      [达到机器精度、无表达式膨胀\ 反向模式一次遍历求全部梯度], [反向模式需暂存前向激活\ 带来显著显存占用], true, accent),
  )

  for (idx, title, mech, pros, cons, is_ad, col) in items {
    let x = idx * (cw + gap)
    // 顶部标题与机理
    unit(draw, (x, 4.05), (x + cw, 5.25),
      align(center)[#text(fill: if is_ad { accent } else { ink })[#title] \ #v(2pt) #tiny(mech)],
      new: is_ad, w: if is_ad { 1.0pt } else { 0.8pt })
    // 优势框
    unit(draw, (x, 2.35), (x + cw, 3.75),
      align(center)[#tiny(text(fill: accent)[*优势*]) \ #v(1pt) #tiny(pros)],
      bg: white, c: accent.lighten(30%), w: 0.7pt)
    // 局限/代价框
    unit(draw, (x, 0.45), (x + cw, 2.05),
      align(center)[#tiny(text(fill: if is_ad { ink } else { warn })[*#if is_ad [工程代价] else [核心瓶颈]*]) \ #v(1pt) #tiny(cons)],
      bg: if is_ad { grey.lighten(40%) } else { warn.lighten(93%) },
      c: if is_ad { ink } else { warn }, w: 0.7pt)
    line((x + cw / 2, 4.05), (x + cw / 2, 3.75), stroke: 0.7pt + ink)
    line((x + cw / 2, 2.35), (x + cw / 2, 2.05), stroke: 0.7pt + ink)
  }

  content((W / 2, 0.05), anchor: "center",
    small[自动微分结合了符号微分的局部精确规则与数值计算的中间值复用，同时支持程序控制流])
})
