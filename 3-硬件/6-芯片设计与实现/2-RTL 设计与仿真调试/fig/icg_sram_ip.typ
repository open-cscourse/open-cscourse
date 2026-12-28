// 3.6.2 标准集成门控时钟（ICG）、编译型 SRAM 包装层与软硬核 IP 总线集成图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左栏 工艺相关单元包装层 ICG 与 SRAM (0 .. 6.70)
  rect((0, 0.10), (6.70, 6.55), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.35, 6.22), anchor: "center", [*工艺相关门控时钟与编译型存储包装层*])

  unit(draw, (0.22, 4.78), (6.48, 5.88),
    [*严禁手写与门拼凑门控时钟 `gclk = clk & en`*\ #tiny[`clk` 高电平期间组合使能 `en` 的任何竞争毛刺\ 会直接穿透与门形成伪时钟沿并破坏时钟树平衡]],
    bg: warn.lighten(92%), c: warn)

  // 标准 ICG 内部结构框
  rect((0.22, 2.50), (6.48, 4.58), radius: 0.10, fill: white, stroke: 0.85pt + okcol)
  content((3.35, 4.32), anchor: "center", small(text(fill: okcol)[*代工厂标准集成门控时钟单元（ICG Wrapper）*]))

  unit(draw, (0.38, 2.68), (2.28, 4.04),
    [*测试或门*\ #tiny[`en | test_en`\ 兼容扫描链]], bg: grey.lighten(35%), c: ink)
  unit(draw, (2.52, 2.68), (4.42, 4.04),
    [*低电平锁存器*\ #tiny[`clk == 0` 采样\ `clk == 1` 闭锁]], bg: okcol.lighten(90%), c: okcol)
  unit(draw, (4.66, 2.68), (6.32, 4.04),
    [*无毛刺与门*\ #tiny[输出纯净门控\ 时钟 `gclk`]], new: true)

  line((2.28, 3.36), (2.52, 3.36), stroke: 0.8pt + ink, mark: arrow(ink))
  line((4.42, 3.36), (4.66, 3.36), stroke: 0.8pt + okcol, mark: arrow(okcol))

  // 编译型 SRAM 双模包装层
  unit(draw, (0.22, 0.28), (6.48, 2.30),
    [*编译型 SRAM 统一行为包装层（`sram_wrapper`）*\ #tiny[对外暴露统一读写使能、字节写掩码与休眠端口\ 功能仿真与原型阶段切行为级数组以加速调测\ 流片综合阶段经条件宏切为代工厂单双口硬宏]],
    new: true)

  // 右栏 软硬核 IP 标准总线集成与顶层边界契约 (6.96 .. 14.20)
  rect((6.96, 0.10), (W, 6.55), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.58, 6.22), anchor: "center", [*软硬核 IP 标准总线集成与跨层次边界*])

  unit(draw, (7.18, 4.72), (10.38, 5.88),
    [*可综合软核 IP*\ #tiny[开源处理器核、DMA\ 源码交付可跨工艺综合]], new: true)
  unit(draw, (10.78, 4.72), (13.98, 5.88),
    [*自研业务加速器*\ #tiny[张量脉动阵列与缓存\ 挂接标准主从握手口]], new: true)

  unit(draw, (7.18, 3.44), (13.98, 4.38),
    [*片上高速 `AXI4` 互连矩阵与 `AXI-to-APB` 配置桥*\ #tiny[统一隔离主从读写时序、地址译码空间与跨时钟域边界]],
    bg: white, c: accent, w: 0.9pt)

  line((8.78, 4.72), (8.78, 4.38), stroke: 0.8pt + accent, mark: arrow(accent))
  line((12.38, 4.72), (12.38, 4.38), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (7.18, 1.78), (9.32, 3.08),
    [*锁相环 `PLL`*\ #tiny[`APB` 配倍频比\ 输出全片主时钟]], bg: warn.lighten(92%), c: warn)
  unit(draw, (9.51, 1.78), (11.65, 3.08),
    [*高速 `SerDes`*\ #tiny[版图硬核 `PHY`\ 串并转换与均衡]], bg: warn.lighten(92%), c: warn)
  unit(draw, (11.84, 1.78), (13.98, 3.08),
    [*内存 `DDR PHY`*\ #tiny[连接数字控制器\ 驱动片外颗粒]], bg: warn.lighten(92%), c: warn)

  line((8.25, 3.44), (8.25, 3.08), stroke: 0.8pt + warn, mark: arrow(warn))
  line((10.58, 3.44), (10.58, 3.08), stroke: 0.8pt + warn, mark: arrow(warn))
  line((12.91, 3.44), (12.91, 3.08), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (7.18, 0.28), (13.98, 1.50),
    [*顶层焊盘环（Pad Ring）与硬核集成契约*\ #tiny[模拟电源、参考时钟与高速差分线直通芯片顶层引脚\ 仿真加载厂商行为模型以核验配置序列与锁定握手]],
    bg: okcol.lighten(90%), c: okcol)
})
