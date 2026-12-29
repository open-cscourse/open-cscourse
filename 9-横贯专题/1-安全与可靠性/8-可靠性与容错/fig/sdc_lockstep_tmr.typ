// 9.1.8 静默数据损坏（SDC）穿透无校验 ALU 盲区与残数校验、双核锁步及三模冗余架构
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.00

  // 左半部 SDC 穿透 ALU 盲区与模 15 残数算术校验
  unit(draw, (0, 0.08), (6.80, 6.52), [], bg: white, c: ink, w: 0.8pt)
  content((3.40, 6.20), anchor: "center", small[*静默数据损坏（SDC）穿透 ECC 盲区与残数拦截*])

  unit(draw, (0.28, 4.72), (2.08, 5.76),
    align(center)[#tiny[*SRAM / 寄存器*\ 含 ECC 校验\ 读出剥离校验]],
    bg: ok.lighten(90%), c: ok, w: 0.75pt)

  line((2.12, 5.24), (2.50, 5.24), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (2.54, 4.72), (4.52, 5.76),
    align(center)[#tiny[#text(fill: warn)[*高频乘加 ALU*]\ 无奇偶通路\ 老化核偶发错]],
    bg: warn.lighten(90%), c: warn, w: 0.85pt)

  line((4.56, 5.24), (4.94, 5.24), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (4.98, 4.72), (6.52, 5.76),
    align(center)[#tiny[*写回 ECC 编码*\ 生成合法新码\ 静默污染全局]],
    bg: warn.lighten(93%), c: warn, w: 0.75pt)

  line((1.18, 4.72), (1.18, 3.30), (1.58, 3.30), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (1.62, 2.70), (4.38, 3.90),
    align(center)[#text(fill: accent)[*并联模 15 残数旁路*]\
      #tiny[$((a mod 15)(b mod 15) + c) mod 15$\ 面积低，捕获 $plus.minus 2^k$ 单比特错]],
    new: true, w: 0.8pt)

  line((5.75, 4.72), (5.75, 3.90), stroke: 0.8pt + warn, mark: arrow(warn))
  line((4.42, 3.30), (4.88, 3.30), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (4.92, 2.70), (6.52, 3.90),
    align(center)[#tiny[*残数核对器*\ 失配当场拦截\ 触发指令重试]],
    bg: gold.lighten(90%), c: gold, w: 0.8pt)

  unit(draw, (0.28, 0.30), (6.52, 2.38),
    align(center)[#small[*老化异常核（Mercurial Cores）猎杀*]\ #v(2pt)
      #tiny[极少数核在特定温压与向量指令下偶发算错，无 MCE\
        引起大模型神秘 `NaN` 发散；须靠空闲间隙确定性\
        黄金已知答案巡检与梯度尖峰监控实时隔离隐患节点]],
    bg: grey.lighten(45%), c: ink.lighten(30%), w: 0.75pt)

  // 右半部 车规 DCLS 双核错拍锁步与航天 TMR 三模冗余
  unit(draw, (7.10, 0.08), (W, 6.52), [], bg: white, c: ink, w: 0.8pt)
  content((10.55, 6.20), anchor: "center", small[*车规错拍双核锁步（DCLS）与航天三模冗余（TMR）*])

  unit(draw, (7.36, 3.66), (13.74, 5.82), [], bg: accent.lighten(95%), c: accent, w: 0.75pt)
  content((10.55, 5.56), anchor: "center", tiny(text(fill: accent)[*车规 ASIL-D 双核错拍锁步（检错停机，两倍核面积）*]))
  unit(draw, (7.58, 4.68), (9.92, 5.28), tiny[*主执行核 Core A*], bg: white, c: accent, w: 0.75pt)
  unit(draw, (10.10, 4.68), (11.46, 5.28), tiny[延迟 $+2$ 拍], bg: gold.lighten(90%), c: gold, w: 0.7pt)
  unit(draw, (7.58, 3.88), (9.92, 4.48), tiny[*影子核 Core B*（$+2$ 拍）], bg: white, c: accent, w: 0.75pt)
  line((9.94, 4.98), (10.08, 4.98), stroke: 0.75pt + accent)
  line((11.48, 4.98), (11.80, 4.66), stroke: 0.75pt + accent, mark: arrow(accent))
  line((9.94, 4.18), (11.80, 4.44), stroke: 0.75pt + accent, mark: arrow(accent))
  unit(draw, (11.84, 3.92), (13.56, 5.22),
    align(center)[#tiny[*硬件比较器*\ 躲同拍毛刺\ 失配即制动]],
    bg: warn.lighten(90%), c: warn, w: 0.8pt)

  unit(draw, (7.36, 0.30), (13.74, 3.42), [], bg: ok.lighten(95%), c: ok, w: 0.75pt)
  content((10.55, 3.16), anchor: "center", tiny(text(fill: ok)[*航天三模冗余 TMR（实时掩蔽单错，三倍面积功耗）*]))
  unit(draw, (7.58, 2.38), (9.68, 2.88), tiny[独立模块 M1（可靠度 $R$）], bg: white, c: ok, w: 0.7pt)
  unit(draw, (7.58, 1.76), (9.68, 2.26), tiny[独立模块 M2（可靠度 $R$）], bg: white, c: ok, w: 0.7pt)
  unit(draw, (7.58, 1.14), (9.68, 1.64), tiny[独立模块 M3（单粒子翻错）], bg: warn.lighten(90%), c: warn, w: 0.7pt)
  line((9.70, 2.63), (10.26, 2.20), stroke: 0.75pt + ok, mark: arrow(ok))
  line((9.70, 2.01), (10.26, 2.01), stroke: 0.75pt + ok, mark: arrow(ok))
  line((9.70, 1.39), (10.26, 1.82), stroke: 0.75pt + warn, mark: arrow(warn))
  unit(draw, (10.30, 1.46), (13.56, 2.74),
    align(center)[#tiny[*多数表决器（Voter $R_v$）*\ 三取二实时掩蔽单错\ $R_"TMR" = R_v (3 R^2 - 2 R^3)$]],
    bg: white, c: ok, w: 0.8pt)
  content((10.55, 0.76), anchor: "center", align(center,
    tiny[$R > 0.5$ 时可靠度跃升，$R < 0.5$ 时反比单模块更差\ 表决器自身为串联单点瓶颈]))
})
