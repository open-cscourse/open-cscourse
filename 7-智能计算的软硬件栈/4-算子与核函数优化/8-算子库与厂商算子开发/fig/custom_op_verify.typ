// 7.4.8 自定义算子框架接入与五级工程验证阶梯
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧框架接入三环节 (x: 0 .. 5.8)
  rect((0, 0.0), (5.8, 7.6), radius: 0.16, fill: bg_grey, stroke: 0.8pt + c_grey)
  content((2.9, 7.15), anchor: "center", text(fill: ink, weight: "medium")[自定义算子框架接入])

  box_node(draw, (0.40, 5.05), (5.40, 6.60),
    [
      #text(fill: c_blue, weight: "medium")[1. 模式声明与元函数] \
      #small[零显存形状推导]
    ],
    tone: "blue")

  line((2.9, 5.05), (2.9, 4.55), stroke: 0.85pt + c_blue, mark: arrow(c_blue))

  box_node(draw, (0.40, 2.85), (5.40, 4.50),
    [
      #text(fill: c_blue, weight: "medium")[2. 设备键多后端分派] \
      #small[按设备标签查表]
    ],
    tone: "blue")

  line((2.9, 2.85), (2.9, 2.35), stroke: 0.85pt + c_blue, mark: arrow(c_blue))

  box_node(draw, (0.40, 0.55), (5.40, 2.30),
    [
      #text(fill: c_blue, weight: "medium")[3. 自动微分反向绑定] \
      #small[存统计摘要片上重算]
    ],
    tone: "blue")

  line((5.82, 3.80), (6.55, 3.80), stroke: 1.0pt + c_grey, mark: arrow(c_grey))

  // 右侧五级工程验证阶梯 (x: 6.6 .. 18.0)
  rect((6.6, 0.0), (18.0, 7.6), radius: 0.16, fill: bg_grey, stroke: 0.8pt + c_grey)
  content((12.3, 7.15), anchor: "center", text(fill: ink, weight: "medium")[五级工程验证阶梯])

  let stages = (
    (5.65, 6.68, "blue", c_blue, [1. 黄金参考双容差核验（$|u - v| <= "atol" + "rtol" dot |v|$）]),
    (4.32, 5.35, "blue", c_blue, [2. 素数尾块、空张量与非连续跨步压力测试]),
    (2.99, 4.02, "orange", c_orange, [3. 有限差分数值梯度与反向累加语义校验]),
    (1.66, 2.69, "orange", c_orange, [4. 千次调用显存零泄漏与静态图捕获测试]),
    (0.33, 1.36, "green", c_green, [5. 整网百步训练损失收敛与梯度轨迹对齐]),
  )

  for i in range(5) {
    let (y1, y2, tn, col, txt) = stages.at(i)
    box_node(draw, (7.05, y1), (17.55, y2), text(fill: col, weight: "medium")[#txt], tone: tn)
    if i < 4 {
      let yn = stages.at(i + 1).at(1)
      line((12.3, y1), (12.3, yn + 0.03), stroke: 0.8pt + c_grey, mark: arrow(c_grey))
    }
  }
})
