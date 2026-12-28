// 3.6.2 DPI-C 协同仿真与虚拟外设板卡、静态检查及门级网表后仿真阶梯图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左栏 DPI-C 协同仿真闭环与虚拟板卡 (0 .. 6.70)
  rect((0, 0.10), (6.70, 6.55), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.35, 6.22), anchor: "center", [*DPI-C 跨语言协同仿真与虚拟外设板卡*])

  unit(draw, (0.22, 4.46), (6.48, 5.88),
    [*待测处理器与片上系统 RTL 仿真核*\ #tiny[经 `DPI-C` 标准接口或 `Verilator` C++ 顶层封装\ 在时钟沿或指令退休点与宿主机软件协同交互]],
    new: true)

  unit(draw, (0.22, 2.18), (3.22, 3.96),
    [*指令集参考模型*\ #tiny[衔接第 1.2.5 节差分测试\ 逐条核对退休寄存器态\ 失配当拍转储 `FST` 波形]],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (3.48, 2.18), (6.48, 3.96),
    [*宿主机虚拟板卡*\ #tiny[如 `NVBoard` 映射引脚\ 实时渲染虚拟串口终端\ 拨码开关与 `VGA` 桌面]],
    bg: okcol.lighten(90%), c: okcol)

  line((1.72, 4.46), (1.72, 3.96), stroke: 0.85pt + warn, mark: arrow(warn))
  line((4.98, 4.46), (4.98, 3.96), stroke: 0.85pt + okcol, mark: arrow(okcol))

  unit(draw, (0.22, 0.28), (6.48, 1.90),
    [*软硬协同免上板敏捷闭环*\ #tiny[免除漫长综合上板等待，纯软件环境秒级重编译\ 同步观测指令退休轨迹、屏幕画面与底层信号波形]],
    bg: white, c: accent)

  // 右栏 静态检查与门级网表仿真签核阶梯 (6.96 .. 14.20)
  rect((6.96, 0.10), (W, 6.55), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.58, 6.22), anchor: "center", [*静态检查防线与门级网表后仿真签核阶梯*])

  unit(draw, (7.18, 4.76), (13.98, 5.90),
    [*1. 静态语法 Lint 与结构化 CDC 检查*\ #tiny[毫秒级扫描全网表，拦截位宽截断与组合环\ 自动核验跨时钟域同步结构与重汇聚毛刺]],
    new: true)

  unit(draw, (7.18, 3.30), (13.98, 4.48),
    [*2. RTL 行为级仿真（注意 `X` 态乐观性盲区）*\ #tiny[`if (cond)` 遇 `X` 静默走假分支输出确定值\ 易产生 `X` 态乐观性并掩盖寄存器漏复位隐患]],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (7.18, 1.82), (13.98, 3.02),
    [*3. 综合后零延时门级网表仿真（Zero-Delay GLS）*\ #tiny[标准单元逻辑门严格按四值求值并传播未知态 `X`\ 精准暴露未初始化寄存器与电源域隔离疏漏]],
    bg: okcol.lighten(90%), c: okcol)

  unit(draw, (7.18, 0.28), (13.98, 1.54),
    [*4. 反标 `SDF` 标准延迟文件的带时序后仿真*\ #tiny[反标布局布线真实单元延迟与金属互连寄生延迟\ 在多工艺角下核验复位序列、异步口与时序例外]],
    bg: white, c: accent, w: 0.9pt)

  line((10.58, 4.76), (10.58, 4.48), stroke: 0.8pt + accent, mark: arrow(accent))
  line((10.58, 3.30), (10.58, 3.02), stroke: 0.8pt + warn, mark: arrow(warn))
  line((10.58, 1.82), (10.58, 1.54), stroke: 0.8pt + okcol, mark: arrow(okcol))
})
