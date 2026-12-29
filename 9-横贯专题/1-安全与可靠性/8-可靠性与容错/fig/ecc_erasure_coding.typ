// 9.1.8 (72, 64) 扩展汉明 SEC-DED 伴随式判定与 Chipkill / 里德-所罗门纠删码对照
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.00

  // 左半部 (72, 64) SEC-DED 扩展汉明码
  unit(draw, (0, 0.08), (6.80, 6.46), [], bg: white, c: ink, w: 0.8pt)
  content((3.40, 6.14), anchor: "center", small[*服务器 ECC 内存 (72, 64) 单纠双检（SEC-DED）*])

  unit(draw, (0.28, 5.02), (1.32, 5.74), align(center)[#tiny[*全局偶*\ $p_0$ (1b)]], bg: gold.lighten(88%), c: gold, w: 0.75pt)
  unit(draw, (1.38, 5.02), (3.08, 5.74), align(center)[#tiny[*汉明校验*\ $2^0..2^6$ (7b)]], new: true, w: 0.75pt)
  unit(draw, (3.14, 5.02), (6.52, 5.74), align(center)[#tiny[*非 2 幂位置数据位*\ 64b 载荷（开销 12.5%）]], bg: grey.lighten(30%), c: ink, w: 0.75pt)

  content((3.40, 4.66), anchor: "center", tiny[最小汉明距离 $d_min = 4$（单错自纠 SEC 与双错检出 DED）])

  unit(draw, (0.28, 2.54), (3.28, 4.32),
    align(center)[#text(fill: ok)[*零错直通 (`ok`)*]\ #v(2pt)
      #tiny[`syn == 0, odd == 0`\ 全部奇偶校验闭合\ 提取 64 位无损数据]],
    bg: ok.lighten(92%), c: ok, w: 0.8pt)

  unit(draw, (3.50, 2.54), (6.52, 4.32),
    align(center)[#text(fill: accent)[*单错自纠 (`SEC`)*]\ #v(2pt)
      #tiny[`odd == 1, syn < 72`\ `syn` 指向翻转位下标\ 硬件异或复原并计数]],
    new: true, w: 0.8pt)

  unit(draw, (0.28, 0.36), (3.28, 2.28),
    align(center)[#text(fill: warn)[*双错停机 (`DED`)*]\ #v(2pt)
      #tiny[`syn != 0, odd == 0`\ 检出双比特不可纠错\ 触发 MCE 阻断脏数据]],
    bg: warn.lighten(92%), c: warn, w: 0.8pt)

  unit(draw, (3.50, 0.36), (6.52, 2.28),
    align(center)[#text(fill: gold)[*多位击穿边界*]\ #v(2pt)
      #tiny[3 位以上翻转可能误判\ 整颗 DRAM 颗粒失效\ 须升级至 Chipkill]],
    bg: gold.lighten(92%), c: gold, w: 0.8pt)

  // 右半部 Chipkill 与 (10, 4) 里德-所罗门纠删码
  unit(draw, (7.10, 0.08), (W, 6.46), [], bg: white, c: ink, w: 0.8pt)
  content((10.55, 6.14), anchor: "center", small[*Chipkill 整芯容错与 (k, m) 里德-所罗门纠删码*])

  unit(draw, (7.38, 3.88), (13.72, 5.74),
    align(center)[#text(fill: accent)[*Chipkill-Correct 跨颗粒符号纠错*]\ #v(2pt)
      #tiny[单颗 DRAM 损毁吐出 4/8 位错，击穿 SEC-DED\
        把有限域码字交错分散至 18 或 36 颗颗粒\
        单颗掉线仅污染单符号，内存控制器实时重构]],
    new: true, w: 0.8pt)

  content((10.55, 3.50), anchor: "center", tiny[*100 PB 有效存储池的多副本对比 (10, 4) 纠删码*])

  content((7.38, 2.94), anchor: "west", tiny[*三副本*])
  unit(draw, (8.62, 2.66), (10.30, 3.20), tiny[数据 100 PB], bg: ok.lighten(88%), c: ok, w: 0.7pt)
  unit(draw, (10.30, 2.66), (11.98, 3.20), tiny[副本二 100], bg: warn.lighten(88%), c: warn, w: 0.7pt)
  unit(draw, (11.98, 2.66), (13.66, 3.20), tiny[副本三 100], bg: warn.lighten(88%), c: warn, w: 0.7pt)
  content((10.55, 2.38), anchor: "center", tiny[裸容量 *300 PB*（3.0 倍），最多容忍 *2 盘*同毁])

  content((7.38, 1.80), anchor: "west", tiny[*(10, 4)*])
  unit(draw, (8.42, 1.52), (10.10, 2.06), tiny[$k = 10$ 数据 100], bg: ok.lighten(88%), c: ok, w: 0.7pt)
  unit(draw, (10.10, 1.52), (10.80, 2.06), tiny[$m = 4$], new: true, w: 0.7pt)
  content((10.90, 1.80), anchor: "west", tiny[*140 PB*（1.4 倍）])

  unit(draw, (7.38, 0.28), (13.72, 1.32),
    align(center)[#tiny[掉盘位置已知即擦除；任取 $k = 10$ 存活片高斯消元\ 即可恢复，容忍*任意 4 盘*同毁，代价为跨盘修复带宽]],
    bg: grey.lighten(45%), c: ink.lighten(30%), w: 0.7pt)
})
