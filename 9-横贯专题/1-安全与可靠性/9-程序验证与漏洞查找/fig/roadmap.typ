// 9.1.9 程序验证与漏洞查找开篇逻辑结构导图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.25
  let gap = 0.60
  let W = 3 * bw + 2 * gap // 13.95 cm

  unit(draw, (0, 5.42), (W, 6.46),
    align(center)[*问题起点（承接 9.1.8 硬件冗余边界与 9.1.2 软件逻辑漏洞）*\
      #small[硬件三模冗余仅能掩蔽独立随机故障，同源软件缺陷会在全副本一致算错；有限手工测试仅证缺陷存在而难证无错]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.42), (bw / 2, 4.76), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、数理规约与证明支柱], [*程序规约与形式化验证*],
      [安全与活性规约及假设边界 \ 霍尔三元组、WP 与循环不变式 \ SMT 求解器与有限状态模型检测]),
    (1 * (bw + gap), [二、极小 TCB 端到端落地], [*系统软件的形式化验证*],
      [seL4 微内核源码至机器码精化 \ CompCert 可信编译器语义保持 \ FSCQ 崩溃安全与常数时间密码库]),
    (2 * (bw + gap), [三、千万行级规模化猎杀], [*自动化漏洞查找*],
      [覆盖率引导灰盒模糊测试进化 \ ASan 影子内存与红区实时放大 \ 混合符号执行约束翻转协同破关]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.52), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 2.00), (x + bw, 4.26),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([工业\ 落地], [规模\ 互补])
  for i in range(2) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 3.13), (x_to - 0.04, 3.13), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.58), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 2 * (bw + gap) + bw / 2
  line((x_last, 2.00), (x_last, 1.40), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.70), anchor: "east", tiny[按 TCB 规模分层治理确定性缺陷])

  unit(draw, (0, 0.08), (W, 1.36),
    align(center)[*现代高保障软件工程双轨治理范式*\
      #tiny[在微内核、编译器、共识协议与密码核心投入形式化证明（5 至 20 倍证明脚本根除整类逻辑错误）\ 在数千万行通用应用与解析器集群持续运行灰盒模糊测试、混合符号执行与动态消毒器流水线]],
    bg: ok.lighten(92%), c: ok, w: 0.85pt)
})
