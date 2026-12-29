// 7.3.3 横向同源输入并行合并与推理期批归一化参数编译期折叠
#import "common.typ": *
#show: page-setup

#canvas(length: 0.78cm, {
  import draw: *
  let pw = 8.3
  let gap = 0.8

  // (a) 左栏：横向同源输入并行融合
  let x0 = 0.0
  rect((x0, 0.0), (x0 + pw, 8.2), radius: 0.18, fill: green-bg, stroke: 0.85pt + green-s)
  content((x0 + pw / 2, 7.65), anchor: "center", text(fill: green-s, weight: "medium")[（a）横向同源输入并行融合])

  box-node(draw, (x0 + 1.2, 6.15), (x0 + pw - 1.2, 7.15),
    [共享输入张量 X（HBM 仅读一次）], fill-c: white, stroke-c: green-s)
  line((x0 + pw / 2, 6.15), (x0 + pw / 2, 5.55), stroke: 0.9pt + green-s, mark: arr(green-s))

  rect((x0 + 0.55, 2.95), (x0 + pw - 0.55, 5.55), radius: 0.16, fill: green-f,
    stroke: (paint: green-s, thickness: 0.95pt, dash: "dashed"))
  content((x0 + pw / 2, 5.10), anchor: "center", sm(text(fill: green-s)[拼接权重宽矩阵乘单次核函数]))

  let bx = (x0 + 0.85, x0 + 3.15, x0 + 5.45)
  let bt = ([`X @ WQ`], [`X @ WK`], [`X @ WV`])
  for i in range(3) {
    box-node(draw, (bx.at(i), 3.30), (bx.at(i) + 2.0, 4.65),
      [#bt.at(i) \ #sm[片上复用 X]], fill-c: white, stroke-c: green-s)
  }

  line((x0 + pw / 2, 2.95), (x0 + pw / 2, 2.40), stroke: 0.9pt + green-s, mark: arr(green-s))
  box-node(draw, (x0 + 0.75, 0.45), (x0 + pw - 0.75, 2.40),
    [并行写出 Q, K, V 三路投影 \ #sm(text(fill: green-s)[3 次启动合为 1 次，省去 2 次重读 X])],
    fill-c: white, stroke-c: green-s)

  // (b) 右栏：推理期批归一化参数代数折叠
  let x1 = pw + gap
  rect((x1, 0.0), (x1 + pw, 8.2), radius: 0.18, fill: blue-bg, stroke: 0.85pt + blue-s)
  content((x1 + pw / 2, 7.65), anchor: "center", text(fill: blue-s, weight: "medium")[（b）推理期批归一化编译期折叠])

  box-node(draw, (x1 + 0.65, 5.85), (x1 + 3.95, 7.10),
    [前驱线性或卷积 \ #sm[权重 $w$，偏置 $b$]], fill-c: white, stroke-c: grey-s)
  line((x1 + 3.95, 6.47), (x1 + 4.45, 6.47), stroke: 0.85pt + orange-s, mark: arr(orange-s))
  box-node(draw, (x1 + 4.45, 5.85), (x1 + pw - 0.65, 7.10),
    [冻结 `BatchNorm` \ #sm[常量 $mu, sigma^2, gamma, beta$]], fill-c: orange-f, stroke-c: orange-s)

  line((x1 + pw / 2, 5.75), (x1 + pw / 2, 4.95), stroke: 1.0pt + blue-s, mark: arr(blue-s))
  content((x1 + pw / 2 + 0.25, 5.35), anchor: "west", sm(text(fill: blue-s)[编译期预计算吸收]))

  box-node(draw, (x1 + 0.75, 2.75), (x1 + pw - 0.75, 4.85),
    [折叠后单一线性或卷积核函数 \ #sm[$tilde(w) = s dot w, quad tilde(b) = s(b - mu) + beta$]],
    fill-c: blue-f, stroke-c: blue-s)

  box-node(draw, (x1 + 0.75, 0.45), (x1 + pw - 0.75, 2.30),
    [图内直接删去 `BatchNorm` 节点 \ #sm(text(fill: blue-s)[运行期零额外访存与零启动开销])],
    fill-c: white, stroke-c: blue-s)
})
