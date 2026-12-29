// 9.1.1 安全基础与攻击案例开篇逻辑结构导图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.25
  let gap = 0.60
  let W = 3 * bw + 2 * gap  // 13.95 cm

  unit(draw, (0, 5.30), (W, 6.28),
    align(center)[*视角转换（承接第 1 至 8 章软硬件系统栈，开启 9.1 横贯专题）*\
      #small[随机物理故障服从概率分布，主动智能对手专门试探最薄弱边界，须以信任边界统领全局防护]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.30), (bw / 2, 4.66), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、确立对抗分析框架], [*安全目标、威胁模型与原则*],
      [机密性、完整性与可用性张力 \ 信任边界、攻击面与最小 TCB \ Saltzer-Schroeder 八项原则]),
    (1 * (bw + gap), [二、复盘跨层边界击穿], [*恶意软件与经典攻击案例*],
      [恶意软件驻留分类与杀伤链 \ 莫里斯蠕虫与震网气隙欺骗 \ 供应链投毒与反射放大 DDoS]),
    (2 * (bw + gap), [三、构筑分层监控闭环], [*网络防御与入侵溯源*],
      [纵深防御、零信任与状态防火墙 \ SYN Cookie 与流量清洗机制 \ 贝叶斯基率谬误与因果溯源图]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.42), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.98), (x + bw, 4.16),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([边界\ 失守], [纵深\ 反制])
  for i in range(2) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 3.07), (x_to - 0.04, 3.07), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.52), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 2 * (bw + gap) + bw / 2
  line((x_last, 1.98), (x_last, 1.38), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.68), anchor: "east", tiny[建立 9.1 全节统一对抗标尺])

  unit(draw, (0, 0.08), (W, 1.34),
    align(center)[*统领 9.1.2 至 9.1.10 各层攻防与容错专题*\
      #tiny[内存漏洞(9.1.2)、访问控制与沙箱(9.1.3)、密码协议与安全存储(9.1.4-5)\ 侧信道与物理读干扰(9.1.6-7)、高可靠容错与形式化验证(9.1.8-9)、大模型安全(9.1.10)]],
    new: false, w: 0.85pt)
})
