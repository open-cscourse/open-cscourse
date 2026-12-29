// 并发核函数由浅入深的四级分层排错阶梯
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  let tiers = (
    (0.0, [第一级 静态断言], [`tl.static_assert` \ 编译期拦截非二次幂 \ 与分块内维不匹配], grey-f, grey-s),
    (4.4, [第二级 主机解释], [`TRITON_INTERPRET=1` \ 主机单步核查指针 \ 偏移与尾块掩码], blue-f, blue-s),
    (8.8, [第三级 两级插桩], [语句摘要锁首现异常 \ 仅对故障语句区间 \ 转储出错并行通道], orange-f, orange-s),
    (13.2, [第四级 回归核验], [质数非整除边角形状 \ 极端幅值与双精度 \ 有限差分梯度检验], green-f, green-s),
  )

  for (idx, (x0, title, body, fc, sc)) in tiers.enumerate() {
    card(
      draw,
      (x0, 1.35),
      (x0 + 3.9, 5.15),
      [#text(weight: "bold", fill: sc)[#title] \ #v(3pt) #small(body)],
      fill: fc,
      stroke-c: sc,
    )
    if idx < 3 {
      line((x0 + 3.9, 3.25), (x0 + 4.4, 3.25), stroke: 0.9pt + sc, mark: arrow-mark(sc))
    }
  }

  line((0.4, 0.55), (16.7, 0.55), stroke: 0.85pt + blue-s, mark: arrow-mark(blue-s))
  content((8.55, 0.20), anchor: "center", small[从左至右设备运行开销逐级增加，先由低成本层级收敛故障范围])
})
