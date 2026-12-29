// 9.1.8 可靠性与容错开篇逻辑结构导图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.00
  let bw3 = 4.28
  let g3 = 0.58

  unit(draw, (0, 6.60), (W, 7.58),
    align(center)[*对手切换（从 9.1.1 至 9.1.7 智能主动攻击者转向无偏物理随机故障与器件老化）*\
      #tiny[随机故障服从概率分布且不专挑薄弱口，纠错编码与模块冗余跨尺度守护单比特至万卡集群]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw3 / 2, 6.60), (bw3 / 2, 6.02), stroke: 0.85pt + ink, mark: arrow(ink))

  let row1 = (
    (0 * (bw3 + g3), [一、量化可靠与可用标尺], [*可靠性指标与高可用*],
      [故障-错误-失效三层链 \ MTTF、MTTR 与浴盆曲线 \ 缩短 MTTR 与万卡串联]),
    (1 * (bw3 + g3), [二、构筑存储通信编码防线], [*检错与纠错码*],
      [汉明距离与奇偶/CRC \ (72, 64) 单纠双检扩展码 \ Chipkill 与纠删码权衡]),
    (2 * (bw3 + g3), [三、追踪无报错隐形算错], [*软错误与静默数据损坏*],
      [宇宙射线单粒子软错误 \ 无校验 ALU 与异常老化核 \ 残数校验与黄金基准巡检]),
  )

  for (x, tag, title, detail) in row1 {
    content((x + bw3 / 2, 5.80), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 3.84), (x + bw3, 5.58),
      align(center)[#text(fill: accent)[#title] \ #v(2pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  for i in range(2) {
    let xf = (i + 1) * bw3 + i * g3
    let xt = (i + 1) * (bw3 + g3)
    line((xf + 0.04, 4.71), (xt - 0.04, 4.71), stroke: 0.85pt + accent, mark: arrow(accent))
  }
  content((bw3 + g3 / 2, 5.04), anchor: "center", tiny(text(fill: accent)[信息\ 冗余]))
  content((2 * bw3 + 1.5 * g3, 5.04), anchor: "center", tiny(text(fill: accent)[突破\ ECC]))

  let x_r3 = 2 * (bw3 + g3) + bw3 / 2
  line((x_r3, 3.84), (x_r3, 3.46), (3.32, 3.46), (3.32, 3.12), stroke: 0.85pt + accent, mark: arrow(accent))

  let bw2 = 6.66
  let g2 = 0.68
  content((bw2 / 2, 2.92), anchor: "center", tiny(text(fill: ok)[*四、架构级掩蔽与回滚恢复*]))
  unit(draw, (0, 1.18), (bw2, 2.70),
    align(center)[#text(fill: ok)[*冗余与容错技术*] \ #v(2pt)
      #tiny[空间、信息、时间与软件多样性四维冗余\ 同源多副本防不住确定性软件逻辑缺陷\ 状态机复制与检查点 Young-Daly 最优周期]],
    bg: ok.lighten(92%), c: ok, w: 0.9pt)

  line((bw2 + 0.05, 1.94), (bw2 + g2 - 0.05, 1.94), stroke: 0.85pt + ok, mark: arrow(ok))
  content((bw2 + g2 / 2, 2.26), anchor: "center", tiny(text(fill: ok)[跨层\ 落地]))

  content((bw2 + g2 + bw2 / 2, 2.92), anchor: "center", tiny(text(fill: gold)[*五、极端场景跨层容错工程*]))
  unit(draw, (bw2 + g2, 1.18), (W, 2.70),
    align(center)[#text(fill: gold)[*高可靠芯片与系统的容错设计*] \ #v(2pt)
      #tiny[车规错拍双核锁步（DCLS）与航天三模冗余\ 内存后台巡检擦洗防止单错累积成双错\ 故障域隔离、优雅降级、背压限流与混沌工程]],
    bg: gold.lighten(92%), c: gold, w: 0.9pt)

  line((W / 2, 1.18), (W / 2, 0.78), stroke: 0.85pt + ink, mark: arrow(ink))
  unit(draw, (0, 0.04), (W, 0.74),
    align(center)[#tiny[*衔接 9.1.9 程序验证与漏洞查找*（硬件冗余专治随机物理故障，确定性逻辑缺陷须靠形式化验证与自动化测试根除）]],
    new: false, w: 0.8pt)
})
