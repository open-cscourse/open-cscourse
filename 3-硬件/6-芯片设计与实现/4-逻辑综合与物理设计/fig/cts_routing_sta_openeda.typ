// 3.6.4 时钟树综合（CTS）、两步自动布线、STA 缓冲收敛与开源 EDA 工具链图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏 [0, 6.85] 时钟树综合、全局/详细布线与 STA 收敛
  rect((0, 0), (6.85, 6.35), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.42, 6.06), anchor: "center", [*时钟树、两步布线与 STA 收敛*])

  unit(draw, (0.28, 4.30), (6.58, 5.68),
    align(center)[*时钟树综合（`CTS`）生成对称缓冲树*\
      #v(2pt)
      #tiny[百万触发器大扇出若按普通网布线将致偏斜失控\
      `CTS` 依真实坐标插入平衡缓冲树，对齐插入延迟\
      严控*时钟偏斜* $delta_"skew" = t_"clk,cap" - t_"clk,launch"$]],
    bg: white, c: accent)

  line((3.42, 4.30), (3.42, 3.98), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.28, 2.40), (6.58, 3.96),
    align(center)[*全局布线（`GCell`）到详细布线与提取*\
      #v(2pt)
      #tiny[*全局布线*评估粗网格 `GCell` 容量，绕开高拥塞区\
      *详细布线*在正交金属轨道走线打孔，清零 `DRC` 违例\
      提取真实金属寄生 `RC`（`SPEF`）送入多角 `STA`]],
    bg: accent.lighten(92%), c: accent)

  line((3.42, 2.40), (3.42, 2.08), stroke: 0.8pt + okcol, mark: arrow(okcol))

  unit(draw, (0.28, 0.22), (6.58, 2.06),
    align(center)[*建立与保持双端收敛（`500 ps` 周期实测）*\
      #v(2pt)
      #tiny[`P_crit` 借 `+30 ps` 正偏斜使建立达 `+10.0 ps`\
      短路径 `P_short1`（`-5 ps`）与 `P_short2`（`-38 ps`）\
      分别插 `1` 颗与 `2` 颗延迟缓冲，双端裕量全转正]],
    bg: okcol.lighten(91%), c: okcol)

  // 右栏 [7.22, 14.15] 开源 RTL-to-GDSII 工具链与开源硬件生态
  rect((7.22, 0), (14.15, 6.35), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.68, 6.06), anchor: "center", [*开源 EDA 工具链与开源硬件生态*])

  unit(draw, (7.48, 4.62), (13.88, 5.68),
    align(center)[*敏捷硬件构造语言与开源 RISC-V 核*\
      #v(1pt)
      #tiny[`Chisel` 参数化生成 Verilog，集成 `RISC-V SoC`]],
    bg: white, c: ink)

  line((10.68, 4.62), (10.68, 4.30), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (7.48, 3.22), (13.88, 4.28),
    align(center)[*开源逻辑综合引擎 `Yosys + ABC`*\
      #v(1pt)
      #tiny[执行 `AIG` 布尔化简并映射至开源 `.lib` 单元网表]],
    bg: accent.lighten(92%), c: accent)

  line((10.68, 3.22), (10.68, 2.90), stroke: 0.8pt + okcol, mark: arrow(okcol))

  unit(draw, (7.48, 1.48), (13.88, 2.88),
    align(center)[*一体化物理实现平台 `OpenROAD`*\
      #v(2pt)
      #tiny[含布图供电、`RePlAce` 布局、`TritonCTS` 时钟树\
      `TritonRoute` 布线与 `OpenSTA` 签核，全自动收敛]],
    bg: okcol.lighten(91%), c: okcol)

  line((10.68, 1.48), (10.68, 1.16), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (7.48, 0.22), (13.88, 1.14),
    align(center)[*开源 PDK（`SkyWater / IHP 130 nm`）*\
      #v(1pt)
      #tiny[公开完整库文件与规则，支撑教学与拼车敏捷流片]],
    bg: warn.lighten(92%), c: warn)
})
