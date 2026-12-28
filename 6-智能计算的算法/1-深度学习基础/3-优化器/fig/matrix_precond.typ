// 6.1.3 逐元素对角缩放、克罗内克积预条件与牛顿—舒尔茨矩阵正交化对比。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 4.38
  let gap = 0.52
  let W = 3 * cw + 2 * gap  // 14.18 cm

  let panels = (
    (0 * (cw + gap), [一、标量逐元素对角缩放], [Adam / RMSProp]),
    (1 * (cw + gap), [二、双侧克罗内克积预条件], [K-FAC / Shampoo]),
    (2 * (cw + gap), [三、无求逆正交化谱白化], [牛顿—舒尔茨迭代与 Muon]),
  )

  for (idx, item) in panels.enumerate() {
    let x = item.at(0)
    let tag = item.at(1)
    let sub = item.at(2)
    let is_hi = idx == 2
    rect((x, 0), (x + cw, 5.65), radius: 0.10,
      fill: if is_hi { accent.lighten(95%) } else { white },
      stroke: (if is_hi { 0.9pt + accent } else { 0.8pt + ink }))
    content((x + cw / 2, 5.30), anchor: "center", small(text(fill: if is_hi { accent } else { ink })[*#tag*]))
    content((x + cw / 2, 4.92), anchor: "center", tiny[#sub])
  }

  // 栏 1
  let x1 = 0
  unit(draw, (x1 + 0.28, 3.32), (x1 + cw - 0.28, 4.56),
    tiny[把二维权重 $W in RR^(m times n)$ 展平 \ 仅维护对角元素平方均值 \ $Delta W = - eta M_t / (sqrt(V_t) + epsilon)$],
    bg: grey.lighten(35%), c: ink, w: 0.7pt)

  let c1x = x1 + cw / 2
  let c1y = 2.40
  circle((c1x, c1y), radius: (1.45, 0.42), stroke: 0.85pt + warn, fill: warn.lighten(93%))
  content((c1x, c1y), anchor: "center", tiny(text(fill: warn)[奇异值仍高度分化]))

  unit(draw, (x1 + 0.22, 0.20), (x1 + cw - 0.22, 1.66),
    tiny[*优势与局限* \ 开销 $O(m n)$ 与参数同阶 \ 忽略行列神经元交叉协方差 \ 低奇异值方向学习依然缓慢],
    bg: white, c: ink, w: 0.7pt)

  // 栏 2
  let x2 = cw + gap
  unit(draw, (x2 + 0.22, 3.52), (x2 + 1.36, 4.54), tiny[$L^(-1\/4)$ \ $(m times m)$], new: true, w: 0.75pt)
  unit(draw, (x2 + 1.48, 3.52), (x2 + 2.90, 4.54), tiny[梯度或动量 \ $G_t$ \ $(m times n)$], bg: white, c: ink, w: 0.75pt)
  unit(draw, (x2 + 3.02, 3.52), (x2 + cw - 0.22, 4.54), tiny[$R^(-1\/4)$ \ $(n times n)$], new: true, w: 0.75pt)

  unit(draw, (x2 + 0.20, 1.92), (x2 + cw - 0.20, 3.24),
    tiny[用 $L times.o R$ 近似全曲率矩阵 \ 存储从 $O(m^2 n^2)$ 降至 $O(m^2 + n^2)$ \ 同时校正输入列与输出行耦合],
    bg: grey.lighten(35%), c: ink, w: 0.7pt)

  unit(draw, (x2 + 0.22, 0.20), (x2 + cw - 0.22, 1.66),
    tiny[*优势与局限* \ 捕捉层内二维张量曲率结构 \ 仍需间隔若干步计算矩阵幂根 \ 单精度特征分解通信开销较高],
    bg: white, c: ink, w: 0.7pt)

  // 栏 3
  let x3 = 2 * (cw + gap)
  unit(draw, (x3 + 0.22, 3.36), (x3 + cw - 0.22, 4.56),
    tiny[动量极分解 $M_t = U Sigma V^top$ \ 五次多项式 5 步纯矩阵乘迭代 \ $X_(k+1) = a X_k + b A_k X_k + c A_k^2 X_k$],
    new: true, w: 0.8pt)

  let c3x = x3 + cw / 2
  let c3y = 2.46
  circle((c3x, c3y), radius: (0.64, 0.64), stroke: 0.95pt + ok_col, fill: ok_col.lighten(90%))
  content((c3x, c3y), anchor: "center", tiny(text(fill: ok_col)[*谱白化* \ $sigma_i approx 1$]))
  content((x3 + 0.34, 2.46), anchor: "west", tiny[$U V^top$])

  unit(draw, (x3 + 0.22, 0.20), (x3 + cw - 0.22, 1.66),
    tiny[*Muon 工程分工* \ 零求逆直跑半精度张量核心 \ 二维隐藏层权重走正交化更新 \ 一维参数与词嵌入层交由 AdamW],
    bg: white, c: accent, w: 0.8pt)
})
