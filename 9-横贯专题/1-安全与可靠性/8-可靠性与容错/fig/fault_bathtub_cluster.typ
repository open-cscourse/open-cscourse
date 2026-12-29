// 9.1.8 故障-错误-失效三层因果链、浴盆曲线与万卡串联集群缩放
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.00

  // 上半部 故障 -> 错误 -> 失效 三层传播链
  unit(draw, (0, 5.10), (W, 7.04), [], bg: grey.lighten(55%), c: ink.lighten(40%), w: 0.65pt)
  content((W / 2, 6.78), anchor: "center", small[*故障-错误-失效（Fault-Error-Failure）三层因果传播链与容错截断防线*])

  unit(draw, (0.32, 5.32), (4.12, 6.50),
    align(center)[#text(fill: gold)[*故障（Fault）*] \ #tiny[潜伏的物理或代码缺陷 \ 粒子撞击、老化或空指针]],
    bg: gold.lighten(92%), c: gold, w: 0.85pt)

  line((4.16, 5.91), (5.06, 5.91), stroke: 0.85pt + ink, mark: arrow(ink))
  content((4.61, 6.23), anchor: "center", tiny[读写或\ 路径激活])

  unit(draw, (5.10, 5.32), (8.90, 6.50),
    align(center)[#text(fill: accent)[*错误（Error）*] \ #tiny[内部状态偏离正确值 \ 寄存器翻位（ECC 掩蔽）]],
    new: true, w: 0.85pt)

  line((8.94, 5.91), (9.84, 5.91), stroke: 0.85pt + warn, mark: arrow(warn))
  content((9.39, 6.23), anchor: "center", tiny(text(fill: warn)[未拦截\ 越过边界]))

  unit(draw, (9.88, 5.32), (13.68, 6.50),
    align(center)[#text(fill: warn)[*失效（Failure）*] \ #tiny[外部行为违背服务规约 \ 超时、宕机或返回脏账]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  // 下左 硬件生命周期失效率浴盆曲线
  unit(draw, (0, 0.08), (6.75, 4.80), [], bg: white, c: ink, w: 0.75pt)
  content((3.38, 4.50), anchor: "center", small[*硬件全生命周期失效率“浴盆曲线”*])

  line((0.78, 0.74), (6.36, 0.74), stroke: 0.8pt + ink, mark: arrow(ink))
  line((0.78, 0.74), (0.78, 4.04), stroke: 0.8pt + ink, mark: arrow(ink))
  content((6.32, 0.44), anchor: "east", tiny[服役时间 $t$])
  content((0.90, 3.96), anchor: "west", tiny[失效率 $lambda(t)$（FIT）])

  line((2.12, 0.74), (2.12, 3.74), stroke: (paint: ink.lighten(45%), thickness: 0.6pt, dash: "dashed"))
  line((4.80, 0.74), (4.80, 3.74), stroke: (paint: ink.lighten(45%), thickness: 0.6pt, dash: "dashed"))

  bezier((0.90, 3.58), (2.12, 1.48), (1.16, 1.85), (1.72, 1.50), stroke: 1.35pt + warn)
  line((2.12, 1.48), (4.80, 1.48), stroke: 1.35pt + accent)
  bezier((4.80, 1.48), (6.14, 3.60), (5.32, 1.50), (5.84, 2.10), stroke: 1.35pt + gold)

  content((1.46, 3.04), anchor: "center", align(center, tiny(text(fill: warn)[*早期夭折*\ 老化筛选])))
  content((3.46, 2.40), anchor: "center", align(center, tiny(text(fill: accent)[*偶然随机期*（恒定 $lambda$）\ $R(t) = e^(-lambda t)$\ $"MTTF" = 1 / lambda$])))
  content((5.54, 3.16), anchor: "center", align(center, tiny(text(fill: gold)[*晚期磨损*\ 电迁移退化\ 预防退役])))
  content((3.46, 1.08), anchor: "center", tiny[$1 "FIT" = 10^(-9) / "h"$（十亿器件小时失效数）])

  // 下右 串联集群失效率放大与缩短 MTTR 高可用杠杆
  unit(draw, (7.05, 0.08), (W, 4.80), [], bg: white, c: ink, w: 0.75pt)
  content((10.52, 4.50), anchor: "center", small[*万卡串联 MTTF 坍塌与高可用 MTTR 杠杆*])

  unit(draw, (7.32, 2.94), (13.72, 4.18),
    align(center)[#text(fill: warn)[*串联同步集群* $"MTTF"_"sys" = "MTTF" / N$]\
      #tiny[单卡 $"MTTF" = 50000 "h"$（约 $5.7$ 年，$20000 "FIT"$）\
        $10000$ 卡同步串联 $"MTTF"_"cluster" = 5.0 "h"$]],
    bg: warn.lighten(93%), c: warn, w: 0.8pt)

  unit(draw, (7.32, 1.44), (13.72, 2.78),
    align(center)[#text(fill: accent)[*可用性杠杆* $A = "MTTF" / ("MTTF" + "MTTR")$]\
      #tiny[基线年停机 $52.6 "min"$；MTTF 翻倍仍停 $26.3 "min"$\
        MTTR 缩十倍至 $0.5 "h"$ 则降至 $5.26 "min"$（五个九）]],
    new: true, w: 0.8pt)

  unit(draw, (7.32, 0.24), (13.72, 1.28),
    align(center)[#tiny[#text(fill: ok)[*独立并联冗余* $A_k = 1 - (1 - A)^k$]\
      须严防共享供电与同源软件*共模故障*破坏独立性]],
    bg: ok.lighten(93%), c: ok, w: 0.75pt)
})
