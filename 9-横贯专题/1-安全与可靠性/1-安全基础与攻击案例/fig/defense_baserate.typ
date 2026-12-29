// 9.1.1 纵深防御流水线与入侵检测系统（IDS）贝叶斯基率谬误定量漏斗图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.95

  // 上半部 纵深防御与零信任分层防线
  rect((0, 3.55), (W, 6.02), radius: 0.11, fill: accent.lighten(96%), stroke: 0.85pt + accent)
  content((W / 2, 5.70), anchor: "center", text(fill: accent)[*纵深防御流水线（外围削峰过滤 + 内网零信任逐跳鉴权）*])

  let bw = 3.12
  let gap = 0.35
  let sx = 0.21
  let layers = (
    ([第一层 边缘清洗], [任意播 Anycast 稀释\ BGP 牵引与速率限制\ 吸收反射放大洪流]),
    ([第二层 传输防护], [无状态 SYN Cookie\ 有状态防火墙连接表\ 拦截半连接与伪造包]),
    ([第三层 零信任网], [应用层反向代理过滤\ 内网跨服务双向 TLS\ 逐次请求最小权限]),
    ([第四层 检测诱捕], [特征与异常 IDS 监控\ 蜜罐低噪声诱捕取证\ 异地只追写审计日志]),
  )
  for (i, (t, d)) in layers.enumerate() {
    let x = sx + i * (bw + gap)
    unit(draw, (x, 3.68), (x + bw, 5.44),
      align(center)[#small(text(fill: accent)[*#t*])\ #tiny(d)],
      bg: white, c: accent)
    if i < 3 {
      line((x + bw + 0.02, 4.56), (x + bw + gap - 0.02, 4.56), stroke: 0.8pt + accent, mark: arrow(accent))
    }
  }

  // 下半部 贝叶斯基率谬误定量漏斗
  rect((0, 0.08), (W, 3.32), radius: 0.11, fill: grey.lighten(40%), stroke: 0.85pt + ink)
  content((W / 2, 3.00), anchor: "center", [*入侵检测贝叶斯基率谬误（总包数 $10^7$，攻击基率 $10^(-5)$，单路检出率 $99.9%$，误报率 $0.1%$）*])

  unit(draw, (0.20, 0.65), (2.40, 2.55),
    align(center)[#small[*线上总包流*]\ #tiny[$N = 10^7$ 个包\ 真实攻击 $100$\ 正常 $9,999,900$]],
    bg: white, c: ink)

  unit(draw, (2.82, 1.76), (6.02, 2.66),
    align(center)[#tiny(text(fill: warn)[*真阳性检出*\ $100 times 99.9% = 99.9$ 条])],
    bg: warn.lighten(90%), c: warn)

  unit(draw, (2.82, 0.32), (6.02, 1.50),
    align(center)[#tiny[*假阳性误报*\ 正常包基数乘 $0.1%$\ 产生约 $10,000$ 条误报]],
    bg: gold.lighten(90%), c: gold)

  line((2.40, 1.98), (2.82, 2.20), stroke: 0.8pt + warn, mark: arrow(warn))
  line((2.40, 1.25), (2.82, 0.92), stroke: 0.8pt + gold, mark: arrow(gold))

  unit(draw, (6.45, 0.42), (9.85, 2.62),
    align(center)[#small(text(fill: warn)[*单检测器告警池*])\ #tiny[总告警约 $10,100$ 条\ 精确率 $"PPV" approx 0.99%$\ 百条告警中 $99$ 条属误报\ 引发安全运营告警疲劳]],
    bg: warn.lighten(93%), c: warn, w: 0.9pt)

  line((6.02, 2.20), (6.45, 1.90), stroke: 0.8pt + warn, mark: arrow(warn))
  line((6.02, 0.92), (6.45, 1.18), stroke: 0.8pt + gold, mark: arrow(gold))

  line((9.85, 1.52), (10.45, 1.52), stroke: 0.9pt + ok, mark: arrow(ok))
  content((10.15, 2.06), anchor: "center", tiny(text(fill: ok)[正交\ 关联]))

  unit(draw, (10.45, 0.42), (13.75, 2.62),
    align(center)[#small(text(fill: ok)[*双正交源关联告警*])\ #tiny[网络特征 + 主机调用关联\ 联合误报率压至 $10^(-6)$\ 真阳性 $99.8$ 对假阳性 $10$\ 精确率跃升至 $90.9%$]],
    bg: ok.lighten(90%), c: ok, w: 0.9pt)
})
