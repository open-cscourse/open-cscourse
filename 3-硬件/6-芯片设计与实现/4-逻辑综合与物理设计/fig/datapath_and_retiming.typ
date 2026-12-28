// 3.6.4 算术数据通路帕累托前沿、门控时钟、寄存器重定时与 WNS/TNS 评估图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏 [0, 6.85] 加法器微结构帕累托前沿与门控时钟插入
  rect((0, 0), (6.85, 6.30), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.42, 6.00), anchor: "center", [*算术微结构权衡与门控时钟插入*])

  unit(draw, (0.28, 3.38), (6.58, 5.64),
    align(center)[*`a + b` 随周期约束自动切换加法器拓扑*\
      #v(3pt)
      #tiny[宽松周期选*行波进位 `RCA`*，面积与延迟均 $O(n)$\
      中等周期选*`Brent-Kung` 树*，紧凑面积兼对数延迟\
      苛刻周期选*`Kogge-Stone` 树*，延迟 $O(log_2 n)$、面积大\
      三者构成面积与延迟平面上的*帕累托前沿*]],
    bg: white, c: accent)

  unit(draw, (0.28, 1.58), (6.58, 3.16),
    align(center)[*集成门控时钟（`ICG`）自动识别与插入*\
      #v(2pt)
      #tiny[识别使能寄存器 `if (en) q <= d`，移除反馈选择器\
      插入锁存型无毛刺 `ICG`，在空闲拍截断局部时钟\
      消除空闲周期寄存器组与时钟支路的无效翻转功耗]],
    bg: okcol.lighten(91%), c: okcol)

  unit(draw, (0.28, 0.24), (6.58, 1.38),
    align(center)[*传统线负载模型（`WLM`）的物理局限*\
      #v(1pt)
      #tiny[仅凭扇出数统计查表估算 RC，缺失二维空间距离\
      纳米互连占主导后演进为带粗略坐标的*物理综合*]],
    bg: warn.lighten(92%), c: warn)

  // 右栏 [7.22, 14.15] 寄存器重定时（Retiming）与 WNS/TNS 指标
  rect((7.22, 0), (14.15, 6.30), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.68, 6.00), anchor: "center", [*寄存器重定时与 WNS / TNS 评估*])

  // 重定时前
  rect((7.48, 4.18), (13.88, 5.64), radius: 0.10, fill: white, stroke: 0.8pt + warn)
  content((10.68, 5.40), anchor: "center",
    tiny(text(fill: warn)[*重定时前切分 `[3, 5]`，瓶颈 `450 ps`，周期 `550 ps`*]))
  unit(draw, (7.68, 4.38), (10.18, 5.10), tiny[*第 1 级 `450 ps`*\ `140+160+150`], bg: warn.lighten(88%), c: warn)
  unit(draw, (10.30, 4.38), (10.72, 5.10), tiny[`FF1`], bg: grey, c: ink)
  unit(draw, (10.84, 4.38), (12.04, 5.10), tiny[*第 2 级*\ `170 ps`], bg: okcol.lighten(90%), c: okcol)
  unit(draw, (12.16, 4.38), (12.58, 5.10), tiny[`FF2`], bg: grey, c: ink)
  unit(draw, (12.70, 4.38), (13.70, 5.10), tiny[*第 3 级*\ `220 ps`], bg: okcol.lighten(90%), c: okcol)

  line((10.68, 4.18), (10.68, 3.82), stroke: 0.85pt + accent, mark: arrow(accent))
  content((10.84, 4.00), anchor: "west", tiny(text(fill: accent)[`FF1`、`FF2` 跨组合子块前移]))

  // 重定时后
  rect((7.48, 2.34), (13.88, 3.80), radius: 0.10, fill: white, stroke: 0.8pt + okcol)
  content((10.68, 3.56), anchor: "center",
    tiny(text(fill: okcol)[*重定时后 `[2, 4]`，峰值 `300 ps`，周期 `400 ps`*]))
  unit(draw, (7.68, 2.54), (9.48, 3.26), tiny[*第 1 级*\ `300 ps`], bg: accent.lighten(90%), c: accent)
  unit(draw, (9.62, 2.54), (10.04, 3.26), tiny[`FF1`], bg: grey, c: ink)
  unit(draw, (10.18, 2.54), (11.68, 3.26), tiny[*第 2 级*\ `240 ps`], bg: okcol.lighten(90%), c: okcol)
  unit(draw, (11.82, 2.54), (12.24, 3.26), tiny[`FF2`], bg: grey, c: ink)
  unit(draw, (12.38, 2.54), (13.70, 3.26), tiny[*第 3 级*\ `300 ps`], bg: accent.lighten(90%), c: accent)

  // WNS vs TNS 底卡
  unit(draw, (7.48, 0.24), (13.88, 2.12),
    align(center)[*时序报告核心裕量指标（实测 3 端点 DAG）*\
      #v(2pt)
      #tiny[端点裕量分别为 `-70 ps`、`-30 ps` 与 `+230 ps`\
      *最差负裕量 `WNS = -70.0 ps`*，锁定最慢路径主频缺口\
      *总负裕量 `TNS = -100.0 ps`*，累加违例端点衡量广度]],
    bg: white, c: ink)
})
