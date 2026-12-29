// 9.1.7 RowHammer 与内存读干扰开篇逻辑结构导图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.10
  let bw3 = 4.40
  let gap3 = 0.45
  let bw2 = 6.82
  let gap2 = 0.46

  unit(draw, (0, 7.12), (W, 8.18),
    align(center)[*跨层物理攻击视角（承接 3.4.1 DRAM 阵列、4.1.8 页表隔离与 9.1.6 侧信道）*\
      #small[侧信道不改一比特偷看机密，RowHammer 仅凭无特权合法读隔空翻转相邻物理行比特击穿硬件隔离]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw3 / 2, 7.12), (bw3 / 2, 6.58), stroke: 0.85pt + ink, mark: arrow(ink))

  let row1 = (
    (0 * (bw3 + gap3), [一、物理成因与提权链条], [*RowHammer 入门*],
      [1T1C 字线耦合与刷新窗口漏电 \ 绕过缓存直击同体与双侧夹击 \ 页表项喷射自映射与故障注入]),
    (1 * (bw3 + gap3), [二、多代芯片实验表征], [*DRAM 读干扰的实测特性*],
      [微缩下阈值自十余万跌至数千 \ 地址加扰空间分布与可重复位 \ 真反相存储单元与条纹温度效应]),
    (2 * (bw3 + gap3), [三、攻击维度物理演进], [*新型读干扰现象*],
      [多行诱饵协同敲击（TRRespass） \ 半双步近邻接力（Half-Double） \ 字线长开持续漏电（RowPress）]),
  )

  for (x, tag, title, detail) in row1 {
    content((x + bw3 / 2, 6.34), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 4.22), (x + bw3, 6.10),
      align(center)[#text(fill: accent)[#title] \ #tiny(detail)],
      new: true, w: 0.9pt)
  }

  for i in range(2) {
    let xf = (i + 1) * bw3 + i * gap3
    let xt = (i + 1) * (bw3 + gap3)
    line((xf + 0.04, 5.16), (xt - 0.04, 5.16), stroke: 0.85pt + accent, mark: arrow(accent))
  }

  let xr = 2 * (bw3 + gap3) + bw3 / 2
  line((xr, 4.22), (xr, 3.80), (bw2 / 2, 3.80), (bw2 / 2, 3.54), stroke: 0.85pt + accent, mark: arrow(accent))

  let row2 = (
    (0, [四、商业缓解攻防复盘], [*工业界 RowHammer 防护*],
      [倍增全局刷新率的带宽能耗代价与算术缺口 \ 单纠双检 ECC 在多比特翻转下的失守（ECCploit） \ 芯片内黑盒定长表 TRR 被挤出击穿与 DDR5 RFM]),
    (bw2 + gap2, [五、可证明安全体系结构], [*架构级 RowHammer 防护*],
      [无状态概率相邻行激活（PARA）及其低阈值开销 \ 紧凑确定性流计数（Graphene，Misra-Gries 上界） \ 主动调度节流（BlockHammer）与随机行交换隔离]),
  )

  for (x, tag, title, detail) in row2 {
    content((x + bw2 / 2, 3.32), anchor: "center", tiny(text(fill: gold)[*#tag*]))
    unit(draw, (x, 1.24), (x + bw2, 3.08),
      align(center)[#text(fill: gold)[#title] \ #tiny(detail)],
      bg: gold.lighten(92%), c: gold, w: 0.9pt)
  }

  line((bw2 + 0.04, 2.16), (bw2 + gap2 - 0.04, 2.16), stroke: 0.85pt + gold, mark: arrow(gold))
  line((bw2 + gap2 + bw2 / 2, 1.24), (bw2 + gap2 + bw2 / 2, 0.86), stroke: 0.85pt + ink, mark: arrow(ink))

  unit(draw, (0, 0.04), (W, 0.82),
    align(center)[*衔接 9.1.8 可靠性与容错* #small[（区分智能对手定向诱发高密度位翻转与自然随机软错误的容错边界）]],
    new: false, w: 0.85pt)
})
