// 9.2.2 受限芯片拓扑 SWAP 路由编译与二维平面表面码纠错晶格示意图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左面板 受限耦合拓扑与 SWAP 路由编译
  rect((0.0, 0.0), (6.75, 5.65), radius: 0.12, fill: lightbg, stroke: 0.7pt + ink.lighten(45%))
  content((3.37, 5.34), small[*受限物理耦合拓扑与量子编译器 `SWAP` 路由*])

  // 硬件线性近邻拓扑示意
  rect((0.22, 3.62), (6.52, 5.04), radius: 0.08, fill: white, stroke: 0.65pt + accent)
  content((3.37, 4.82), tiny[*物理芯片一维近邻耦合图（非相邻比特无直接谐振总线）*])
  for i in range(4) {
    let qx = 1.05 + i * 1.55
    if i < 3 {
      line((qx + 0.31, 4.24), (qx + 1.24, 4.24), stroke: 1.2pt + accent)
    }
    circle((qx, 4.24), radius: 0.30, fill: accent.lighten(88%), stroke: 0.85pt + accent)
    content((qx, 4.24), tiny[$Q_#i$])
  }
  arc((1.05, 4.54), start: 158deg, stop: 22deg, radius: (2.52, 0.22), stroke: (paint: warn, thickness: 0.75pt, dash: "dashed"))
  content((3.37, 3.77), tiny(text(fill: warn)[逻辑线路请求跨距门 `CNOT(q0, q3)`，物理不可直连]))

  // 编译插入 SWAP 线路图
  rect((0.22, 1.38), (6.52, 3.44), radius: 0.08, fill: white, stroke: 0.65pt + purple)
  content((3.37, 3.22), tiny(text(fill: purple)[*编译路由插入 `SWAP` 门搬移量子态并展开为 3 个 `CNOT`*]))
  let wy = (2.86, 2.46, 2.06, 1.66)
  for i in range(4) {
    content((0.55, wy.at(i)), tiny[$Q_#i$])
    line((0.88, wy.at(i)), (3.80, wy.at(i)), stroke: 0.75pt + ink)
  }
  // SWAP(Q0, Q1) at x=1.42
  line((1.42, wy.at(0)), (1.42, wy.at(1)), stroke: 0.9pt + warn)
  line((1.32, wy.at(0) - 0.09), (1.52, wy.at(0) + 0.09), stroke: 0.9pt + warn)
  line((1.32, wy.at(0) + 0.09), (1.52, wy.at(0) - 0.09), stroke: 0.9pt + warn)
  line((1.32, wy.at(1) - 0.09), (1.52, wy.at(1) + 0.09), stroke: 0.9pt + warn)
  line((1.32, wy.at(1) + 0.09), (1.52, wy.at(1) - 0.09), stroke: 0.9pt + warn)

  // SWAP(Q1, Q2) at x=2.30
  line((2.30, wy.at(1)), (2.30, wy.at(2)), stroke: 0.9pt + warn)
  line((2.20, wy.at(1) - 0.09), (2.40, wy.at(1) + 0.09), stroke: 0.9pt + warn)
  line((2.20, wy.at(1) + 0.09), (2.40, wy.at(1) - 0.09), stroke: 0.9pt + warn)
  line((2.20, wy.at(2) - 0.09), (2.40, wy.at(2) + 0.09), stroke: 0.9pt + warn)
  line((2.20, wy.at(2) + 0.09), (2.40, wy.at(2) - 0.09), stroke: 0.9pt + warn)

  // CNOT(Q2, Q3) at x=3.25
  circle((3.25, wy.at(2)), radius: 0.08, fill: ok, stroke: none)
  line((3.25, wy.at(2)), (3.25, wy.at(3) - 0.14), stroke: 0.9pt + ok)
  circle((3.25, wy.at(3)), radius: 0.14, fill: none, stroke: 0.9pt + ok)
  line((3.11, wy.at(3)), (3.39, wy.at(3)), stroke: 0.9pt + ok)

  // SWAP 展开框
  unit(draw, (3.98, 1.50), (6.40, 2.98), bg: warn.lighten(94%), c: warn,
    [#tiny[单次 `SWAP` 拆为 `3 CNOT`\
     物理门数由 `1` 增至 `7`\
     双比特门错误率累乘\
     消耗 $T_1, T_2$ 相干窗口]])

  // 底部保真度公式框
  unit(draw, (0.22, 0.18), (6.52, 1.20), bg: white, c: ink.lighten(30%),
    [#tiny[裸线路保真度随物理门数 $N_(2"Q")$ 与执行时长 $t_("exec")$ 指数衰减\
     $F approx (1 - epsilon_1)^(N_(1"Q")) (1 - epsilon_2)^(N_(2"Q")) exp(-t_("exec") / T_2)$]])

  // 右面板 二维表面码晶格与容错开销
  rect((7.05, 0.0), (14.0, 5.65), radius: 0.12, fill: lightbg, stroke: 0.7pt + ink.lighten(45%))
  content((10.52, 5.34), small[*二维近邻表面码（Surface Code）奇偶校验与容错开销*])

  // 左侧 3x3 数据比特 + 校验辅助比特棋盘格
  rect((7.24, 1.38), (10.58, 5.04), radius: 0.08, fill: white, stroke: 0.65pt + ok)
  content((8.91, 4.78), tiny[*码距 $d=3$ 平面校验晶格*])

  rect((7.91, 3.06), (8.91, 4.06), fill: accent.lighten(86%), stroke: 0.5pt + accent)
  rect((8.91, 2.06), (9.91, 3.06), fill: accent.lighten(86%), stroke: 0.5pt + accent)
  rect((8.91, 3.06), (9.91, 4.06), fill: purple.lighten(88%), stroke: 0.5pt + purple)
  rect((7.91, 2.06), (8.91, 3.06), fill: purple.lighten(88%), stroke: 0.5pt + purple)

  circle((8.41, 3.56), radius: 0.16, fill: accent, stroke: none)
  content((8.41, 3.56), tiny(text(fill: white)[$Z$]))
  circle((9.41, 2.56), radius: 0.16, fill: accent, stroke: none)
  content((9.41, 2.56), tiny(text(fill: white)[$Z$]))
  circle((9.41, 3.56), radius: 0.16, fill: purple, stroke: none)
  content((9.41, 3.56), tiny(text(fill: white)[$X$]))
  circle((8.41, 2.56), radius: 0.16, fill: purple, stroke: none)
  content((8.41, 2.56), tiny(text(fill: white)[$X$]))

  for r in range(3) {
    for c in range(3) {
      let dx = 7.91 + c * 1.0
      let dy = 2.06 + r * 1.0
      circle((dx, dy), radius: 0.17, fill: white, stroke: 1.0pt + ink)
      content((dx, dy), tiny[$D$])
    }
  }
  content((8.91, 1.62), tiny[$D$ 数据比特，$Z, X$ 校验比特])

  // 右侧说明框
  unit(draw, (10.74, 3.28), (13.80, 5.04), bg: white, c: accent,
    [#tiny[*不可克隆下的伴随式提取*\
     仅测量相邻四体奇偶算符\
     $Z_a Z_b Z_c Z_d$ 与 $X_a X_b X_c X_d$\
     定位翻转而不坍缩逻辑态]])

  unit(draw, (10.74, 1.38), (13.80, 3.12), bg: white, c: ok,
    [#tiny[*表面码容错阈值与开销*\
     门错误率 $p < p_("th") approx 1%$ 时\
     逻辑错误率随码距指数压低\
     单逻辑比特需数百物理比特]])

  // 底部对比带
  unit(draw, (7.24, 0.18), (13.80, 1.20), bg: white, c: ink.lighten(30%),
    [#tiny[NISQ 芯片（数十至数百物理比特）尚不足以承载全容错深线路，\
     由此催生“浅层量子线路采样加经典优化器”的混合变分范式]])
})
