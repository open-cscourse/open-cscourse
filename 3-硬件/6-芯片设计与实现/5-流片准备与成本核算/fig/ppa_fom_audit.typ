// 3.6.5 芯片 PPA 与综合品质因数（FoM）核算陷阱拆解对比同口径诚实评估规范图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏 [0, 6.85] 宣传白皮书常见失真陷阱
  rect((0, 0), (6.85, 6.95), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.42, 6.62), anchor: "center", text(fill: warn)[*失真宣传陷阱（虚高 6 至 8 倍）*])

  unit(draw, (0.28, 4.74), (6.57, 6.26),
    align(center)[*陷阱一，混报低位宽与稀疏倍率*\
      #tiny[隐去精度标签，把 `2:4` 稀疏（`81.92 TOPS`）\
      或 `INT4` 吞吐直接对比稠密 `INT8 / FP16` 基线\
      令账面峰值算力凭空翻升 `2` 至 `4` 倍]],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (0.28, 3.04), (6.57, 4.56),
    align(center)[*陷阱二，分母仅计裸乘加阵列面积*\
      #tiny[仅除以 `6.25 mm²` 乘加核，剔除占全片四分之三\
      的片上 `SRAM` 与互连外围，把面积效率虚抬至\
      `13.11 TOPS/mm²`（较真实值*虚高 `8.0` 倍*）]],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (0.28, 1.34), (6.57, 2.86),
    align(center)[*陷阱三，跨电压角拼接与漏计访存*\
      #tiny[拿高压超频角报算力，却拼凑 `0.55 V` 低频角\
      （`400 MHz, 1.6 W`）报稀疏能效 `16.38 TOPS/W`\
      （*虚高 `6.4` 倍*），且漏计缓存与片外访存功耗]],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (0.28, 0.22), (6.57, 1.18),
    align(center)[#tiny[*工程危害*，两套互斥工作点无法同刻并存\
      严重误导下游供电散热与集群选型设计]],
    bg: white, c: warn)

  // 右栏 [7.22, 14.15] 同口径诚实系统工程评估规范
  rect((7.22, 0), (14.15, 6.95), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.68, 6.62), anchor: "center", text(fill: okcol)[*同口径（Iso-metric）诚实评估规范*])

  unit(draw, (7.48, 4.74), (13.88, 6.26),
    align(center)[*规范一，锁定精度稠密度与有效吞吐*\
      #tiny[在 `0.85 V, 1.25 GHz` 核算 `16,384` 稠密 `INT8`\
      乘加器峰值 `40.96 TOPS`（每拍计 `2` 次运算）\
      并报真实负载 `64%` 利用率有效吞吐 `26.21 TOPS`]],
    bg: okcol.lighten(91%), c: okcol)

  unit(draw, (7.48, 3.04), (13.88, 4.56),
    align(center)[*规范二，统一采用全芯片面积分母*\
      #tiny[分母计入完整 `25.0 mm²` 裸片（含全部 `SRAM`、\
      控制器与接口），真实面积效率 `1.638 TOPS/mm²`\
      直接对应每单位算力的晶圆硅片制造成本]],
    bg: okcol.lighten(91%), c: okcol)

  unit(draw, (7.48, 1.34), (13.88, 2.86),
    align(center)[*规范三，单工作点全芯片总功耗核算*\
      #tiny[在同一 `1.25 GHz` 点测算含阵列、缓存与时钟的\
      总功耗 `16.0 W`，真实能效为 `2.56 TOPS/W`\
      （即 `0.3906 pJ/op`），并同时声明批大小与延迟]],
    bg: okcol.lighten(91%), c: okcol)

  unit(draw, (7.48, 0.22), (13.88, 1.18),
    align(center)[#tiny[*横向对比铁律*，严格对齐同工艺（`Iso-process`）、\
      同全片面积（`Iso-area`）或同热功耗（`Iso-power`）]],
    bg: white, c: accent)
})
