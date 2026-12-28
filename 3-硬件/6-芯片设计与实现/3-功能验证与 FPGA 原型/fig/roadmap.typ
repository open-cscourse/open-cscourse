// 3.6.3 功能验证与 FPGA 原型开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 6.02),
    align(center)[*百亿晶体管芯片如何在流片前锁定功能零缺陷并依托可重构硬件加速系统验证*\
      #small[围绕千万美元不可逆流片风险，串联覆盖率闭环测试平台、差分与形式化验证、FPGA 架构及原型加速]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、覆盖率与测试平台], [*UVM 分层与双覆盖*],
      [不可逆流片高昂代价 \ 受约束随机事务激励 \ 代码与交叉覆盖收敛]),
    (1 * (bw + gap), [二、差分与形式化验证], [*锁步比对与模型检验*],
      [C++ 参考模型锁步比 \ 异步中断与外设同步 \ SVA 断言与有界检验]),
    (2 * (bw + gap), [三、FPGA 结构与流程], [*查找表与可编程互连*],
      [SRAM 查找表逻辑片 \ 硬化存储与乘累加块 \ 映射装箱与拥塞布线]),
    (3 * (bw + gap), [四、FPGA 原型与加速], [*实机启动与定制加速*],
      [兆赫兹原型启动系统 \ 门控时钟与多片分割 \ 低延迟加速与成本线]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([完备\ 裁决], [硬件\ 重构], [系统\ 落地])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[签署前端功能冻结并支撑定制加速])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接前端 RTL 仿真与后端综合实现，贯通硅前正确性签核与可重构计算落地*\
      #small[承接第 1.2.5 节测试与第 3.6.2 节 RTL 仿真，铺垫第 3.6.4 节综合等价性核验与第 3.6.5 节流片成本核算]],
    new: false, w: 0.85pt)
})
