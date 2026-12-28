// 7.3.3 盲目过度融合的性能退化陷阱与低比特权重（W4A16）片上即时反量化融合对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let pw = 6.80
  let gap = 0.60
  // 总宽度 6.80 * 2 + 0.60 = 14.20 cm

  // --- 左栏 过度融合的两类性能退化反例 ---
  let x0 = 0.0
  rect((x0, 0.10), (x0 + pw, 6.45), radius: 0.12, fill: warn.lighten(95%), stroke: 0.8pt + warn)
  content((x0 + pw / 2, 6.12), anchor: "center", small(text(fill: warn)[*（a）盲目过度融合引发的两类性能退化机理*]))

  // 上半框 寄存器溢出
  rect((x0 + 0.22, 3.38), (x0 + pw - 0.22, 5.76), radius: 0.10, fill: white, stroke: 0.75pt + warn)
  content((x0 + pw / 2, 5.46), anchor: "center", tiny(text(fill: warn)[*陷阱一 宽分支强融导致片上寄存器溢出（Spilling）*]))
  unit(draw, (x0 + 0.38, 4.38), (x0 + 3.22, 5.18),
    align(center)[#tiny[巨型融合核同时驻留 \ 十余路活跃中间变量]], bg: warn.lighten(90%), c: warn, w: 0.7pt)
  line((x0 + 3.22, 4.78), (x0 + 3.60, 4.78), stroke: 0.8pt + warn, mark: arrow(warn))
  unit(draw, (x0 + 3.60, 4.38), (x0 + pw - 0.38, 5.18),
    align(center)[#tiny[突破单线程寄存器上限 \ 活跃线程束并发度骤降]], bg: warn.lighten(90%), c: warn, w: 0.7pt)
  unit(draw, (x0 + 0.38, 3.52), (x0 + pw - 0.38, 4.24),
    align(center)[#tiny(text(fill: warn)[溢出变量被退回片外局部内存（物理位于 HBM） \ 导致隐式片外读写流量与访存延迟反而上升])],
    bg: warn.lighten(86%), c: warn, w: 0.7pt)

  // 下半框 公共前驱重复计算
  rect((x0 + 0.22, 0.24), (x0 + pw - 0.22, 3.18), radius: 0.10, fill: white, stroke: 0.75pt + amber)
  content((x0 + pw / 2, 2.88), anchor: "center", tiny(text(fill: amber)[*陷阱二 跨异构消费者内联重算高代价公共前驱*]))
  unit(draw, (x0 + 0.38, 1.44), (x0 + 2.52, 2.54),
    align(center)[#tiny[*重算力前驱 `u`* \ 下游 `v1` 与 `v2` \ 网格不兼容]], bg: amber.lighten(90%), c: amber, w: 0.7pt)
  line((x0 + 2.52, 2.18), (x0 + 3.18, 2.28), stroke: 0.8pt + amber, mark: arrow(amber))
  line((x0 + 2.52, 1.78), (x0 + 3.18, 1.66), stroke: 0.8pt + amber, mark: arrow(amber))
  unit(draw, (x0 + 3.18, 2.02), (x0 + pw - 0.38, 2.54),
    align(center)[#tiny[核 `K1` 内联重算一遍 `u` 与 `v1`]], bg: amber.lighten(90%), c: amber, w: 0.7pt)
  unit(draw, (x0 + 3.18, 1.42), (x0 + pw - 0.38, 1.94),
    align(center)[#tiny[核 `K2` 内联重算一遍 `u` 与 `v2`]], bg: amber.lighten(90%), c: amber, w: 0.7pt)
  unit(draw, (x0 + 0.38, 0.38), (x0 + pw - 0.38, 1.24),
    align(center)[#tiny[虽省去 1 次 `u` 的写出，却令 `u` 的输入读取与计算翻倍 \ 对高代价前驱直接落地片外显存一次反而更快]],
    bg: grey, c: ink, w: 0.65pt)

  // --- 右栏 W4A16 低比特权重量化即时反量化融合 ---
  let x1 = pw + gap
  rect((x1, 0.10), (x1 + pw, 6.45), radius: 0.12, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((x1 + pw / 2, 6.12), anchor: "center", small(text(fill: accent)[*（b）低比特权重（W4A16）即时反量化与矩阵乘融合*]))

  // 上方反例 独立反量化核函数
  rect((x1 + 0.22, 3.82), (x1 + pw - 0.22, 5.76), radius: 0.10, fill: white, stroke: 0.75pt + warn)
  content((x1 + pw / 2, 5.46), anchor: "center", tiny(text(fill: warn)[*未融合两步执行（片外流量反增至每参数 4.5 字节）*]))
  unit(draw, (x1 + 0.36, 4.46), (x1 + 2.16, 5.18),
    align(center)[#tiny[读 `INT4` 权重 \ `0.5 B/参数`]], bg: grey, c: ink, w: 0.65pt)
  line((x1 + 2.16, 4.82), (x1 + 2.48, 4.82), stroke: 0.75pt + warn, mark: arrow(warn))
  unit(draw, (x1 + 2.48, 4.46), (x1 + 4.42, 5.18),
    align(center)[#tiny[独立反量化核 \ 写出 `FP16`]], bg: warn.lighten(90%), c: warn, w: 0.7pt)
  line((x1 + 4.42, 4.82), (x1 + 4.74, 4.82), stroke: 0.75pt + warn, mark: arrow(warn))
  unit(draw, (x1 + 4.74, 4.46), (x1 + pw - 0.36, 5.18),
    align(center)[#tiny[`MatMul` 重读 \ `FP16` 矩阵]], bg: warn.lighten(90%), c: warn, w: 0.7pt)
  content((x1 + pw / 2, 4.10), anchor: "center", tiny(text(fill: warn)[片外额外写读各 2.0 B，彻底丧失量化省带宽收益]))

  // 下方正例 图算前奏即时反量化融合
  rect((x1 + 0.22, 0.24), (x1 + pw - 0.22, 3.60), radius: 0.10, fill: accent.lighten(87%), stroke: (paint: accent, thickness: 0.9pt, dash: "dashed"))
  content((x1 + pw / 2, 3.32), anchor: "center", tiny(text(fill: accent)[*图算前奏融合核（每参数片外读取仅约 0.5 字节）*]))

  unit(draw, (x1 + 0.36, 1.90), (x1 + 2.22, 3.02),
    align(center)[#tiny[HBM 流式读 \ `INT4` 分块 \ 与缩放因子]], bg: white, c: accent, w: 0.75pt)
  line((x1 + 2.22, 2.46), (x1 + 2.50, 2.46), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (x1 + 2.50, 1.90), (x1 + 4.54, 3.02),
    align(center)[#tiny[*寄存器解包* \ 位移掩码还原 \ $s dot (q - z)$]], bg: white, c: accent, w: 0.75pt)
  line((x1 + 4.54, 2.46), (x1 + 4.82, 2.46), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (x1 + 4.82, 1.90), (x1 + pw - 0.36, 3.02),
    align(center)[#tiny[*张量核心累加* \ 直送矩阵指令 \ 尾声写回结果]], bg: white, c: accent, w: 0.75pt)

  unit(draw, (x1 + 0.36, 0.38), (x1 + pw - 0.36, 1.70),
    align(center)[#tiny[*图算融合架构协同收益* \ 图层识别反量化流入矩阵乘子图，下层代码生成器 \ 把解包嵌入加载循环前奏，全精度权重永不落地片外]],
    bg: white, c: accent, w: 0.75pt)
})
