// 8.3.6 长程多步误差级联衰减对比每步确定性验证器局部重试修复曲线图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左半部 定量曲线图框 (x 0.0 .. 7.75, y 0.0 .. 7.20)
  rect((0.0, 0.0), (7.75, 7.20), radius: 0.12, fill: soft, stroke: 0.8pt + ink)
  content((3.88, 6.84), anchor: "center", text(weight: "bold", fill: ink, [
    单步 p=0.95 下长程 T 步端到端成功率衰减与修复曲线
  ]))

  // 绘图区原点 (1.15, 1.05) 宽 6.10 (T 0..50) 高 4.80 (0%..100%)
  let ox = 1.15
  let oy = 1.05
  let pw = 6.10
  let ph = 4.80

  rect((ox, oy), (ox + pw, oy + ph), fill: white, stroke: 0.6pt + grey)

  // 水平网格线 (20%, 40%, 60%, 80%, 100%)
  for pct in (0, 20, 40, 60, 80, 100) {
    let yy = oy + ph * (pct / 100.0)
    line((ox, yy), (ox + pw, yy), stroke: (paint: grey, thickness: 0.5pt))
    content((ox - 0.12, yy), anchor: "east", tiny[#str(pct)%])
  }

  // 垂直网格线 (T = 0, 10, 20, 30, 40, 50)
  for t in (0, 10, 20, 30, 40, 50) {
    let xx = ox + pw * (t / 50.0)
    line((xx, oy), (xx, oy + ph), stroke: (paint: grey, thickness: 0.5pt))
    content((xx, oy - 0.22), anchor: "center", tiny[#str(t)])
  }

  content((ox + pw / 2, 0.32), anchor: "center", small[*串联决策步数 T*])

  // 计算四条曲线坐标点
  // 1. 无验证器 m=1 p_eff = 0.95
  // 2. 不完美验证器 r_v=0.90, m=3 -> q=0.045, p_eff = 0.95*(1-0.045^3)/(1-0.045) = 0.994677
  // 3. 确定性验证器 r_v=1.0, m=2 -> p_eff = 1 - 0.05^2 = 0.9975
  // 4. 确定性验证器 r_v=1.0, m=3 -> p_eff = 1 - 0.05^3 = 0.999875
  let pts_unv = ()
  let pts_part = ()
  let pts_m2 = ()
  let pts_m3 = ()
  for i in range(0, 26) {
    let t = i * 2
    let xx = ox + pw * (t / 50.0)
    pts_unv.push((xx, oy + ph * calc.pow(0.95, t)))
    pts_part.push((xx, oy + ph * calc.pow(0.994677, t)))
    pts_m2.push((xx, oy + ph * calc.pow(0.9975, t)))
    pts_m3.push((xx, oy + ph * calc.pow(0.999875, t)))
  }

  line(..pts_m3, stroke: 1.35pt + okc)
  line(..pts_m2, stroke: 1.35pt + accent)
  line(..pts_part, stroke: 1.25pt + amb)
  line(..pts_unv, stroke: 1.45pt + warn)

  // T=30 关键标注重合线
  let x30 = ox + pw * (30.0 / 50.0)
  line((x30, oy), (x30, oy + ph), stroke: (paint: ink.lighten(40%), thickness: 0.65pt, dash: "dashed"))
  circle((x30, oy + ph * 0.2146), radius: 0.07, fill: warn, stroke: none)
  circle((x30, oy + ph * 0.8520), radius: 0.07, fill: amb, stroke: none)
  circle((x30, oy + ph * 0.9277), radius: 0.07, fill: accent, stroke: none)
  circle((x30, oy + ph * 0.9963), radius: 0.07, fill: okc, stroke: none)

  // 左下空白区白底图例框（在 x<=3.78 即 T<=21.5 区间红线 y>=2.64，完全不遮挡曲线）
  rect((1.22, 1.14), (3.82, 2.52), radius: 0.07, fill: white, stroke: 0.6pt + grey)
  line((1.32, 2.32), (1.62, 2.32), stroke: 1.4pt + okc)
  content((1.70, 2.32), anchor: "west", tiny[#text(fill: okc, [*m=3 (99.6%)*])])
  line((1.32, 1.99), (1.62, 1.99), stroke: 1.4pt + accent)
  content((1.70, 1.99), anchor: "west", tiny[#text(fill: accent, [*m=2 (92.8%)*])])
  line((1.32, 1.66), (1.62, 1.66), stroke: 1.3pt + amb)
  content((1.70, 1.66), anchor: "west", tiny[#text(fill: amb, [*90%检出 (85.2%)*])])
  line((1.32, 1.33), (1.62, 1.33), stroke: 1.45pt + warn)
  content((1.70, 1.33), anchor: "west", tiny[#text(fill: warn, [*无校验 (21.5%)*])])

  // 右半部 单步确定性验证局部拦截修复闭环 (x 8.05 .. 14.20, y 0.0 .. 7.20)
  rect((8.05, 0.0), (14.20, 7.20), radius: 0.12, fill: soft, stroke: 0.8pt + accent)
  content((11.12, 6.84), anchor: "center", text(weight: "bold", fill: accent, [
    单步确定性验证器打破指数衰减的闭环机理
  ]))

  unit(draw, (8.45, 5.30), (13.80, 6.38), bg: white, c: accent, [
    #small[*第 t 步策略动作生成（单次成功率 p）*]\
    #tiny[生成 SQL 查询、代码补丁或结构化工具调用参数]
  ])
  line((11.12, 5.30), (11.12, 4.72), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (8.45, 3.48), (13.80, 4.72), bg: accent.lighten(90%), c: accent, [
    #small[*廉价确定性验证器（检出率 $r_v$）*]\
    #tiny[`AST` 语法树解析、`JSON Schema` 字段校验\ 静态类型检查器、沙箱单元测试与不变量断言]
  ])

  // 左侧打回重试支路
  line((9.75, 3.48), (9.75, 2.85), stroke: 0.85pt + warn, mark: arrow(warn))
  unit(draw, (8.30, 1.65), (11.15, 2.85), bg: warn.lighten(92%), c: warn, [
    #tiny[*检出错误当场拦截*\ 附精确行号报错打回\ 局部重试最多 $m$ 次]
  ])
  line((8.30, 2.25), (8.18, 2.25), stroke: 0.8pt + warn)
  line((8.18, 2.25), (8.18, 5.84), stroke: 0.8pt + warn)
  line((8.18, 5.84), (8.45, 5.84), stroke: 0.8pt + warn, mark: arrow(warn))

  // 右侧放行推进支路
  line((12.55, 3.48), (12.55, 2.85), stroke: 0.85pt + okc, mark: arrow(okc))
  unit(draw, (11.35, 1.65), (13.95, 2.85), bg: okc.lighten(90%), c: okc, [
    #tiny[*验证通过放行*\ 有效单步率升至\ $1 - (1 - p)^m$]
  ])

  unit(draw, (8.30, 0.20), (13.95, 1.44), bg: white, c: ink, [
    #tiny[*核心系统收益* 阻止错误中间结果写入上下文污染后续轮次\ 残留风险仅源于验证器未覆盖的静默漏检 $(1 - p)(1 - r_v)$]
  ])
})
