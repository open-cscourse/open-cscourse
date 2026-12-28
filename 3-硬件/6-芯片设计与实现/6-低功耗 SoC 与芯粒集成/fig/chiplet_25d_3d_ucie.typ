// 3.6.6 2.5D 硅中介层与 3D 铜对铜混合键合剖面及开放 UCIe 协议栈图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏 [0, 7.62] 2.5D CoWoS 硅中介层与 3D 混合键合物理剖面
  rect((0, 0), (7.62, 6.35), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.81, 6.04), anchor: "center", [*2.5D 硅中介层与 3D 混合键合剖面*])

  // 顶部集成散热盖 IHS
  unit(draw, (0.30, 5.26), (7.32, 5.72),
    tiny[*顶部集成散热盖（`IHS`）与导热界面层（主散热通道）*],
    bg: ink.lighten(86%), c: ink)

  // 左侧 HBM 堆栈 (DRAM + TSV + 微凸块)
  unit(draw, (0.38, 2.94), (2.52, 5.14),
    tiny[*`HBM` 内存堆栈*\ 多层 `DRAM` 减薄\ `TSV` + 微凸块\ 近存高宽带访存],
    bg: accent.lighten(89%), c: accent)

  // 右侧 3D 混合键合堆叠 [2.76, 7.26] 宽 4.50 cm
  unit(draw, (2.76, 4.42), (7.26, 5.14),
    tiny[*上层 `3 nm` 计算芯粒（`110 W`）*\ 紧贴散热盖，峰值结温 `59.0 ℃`],
    bg: warn.lighten(88%), c: warn)

  // 无凸块 Cu-Cu 混合键合界面条
  unit(draw, (2.76, 3.68), (7.26, 4.40),
    tiny[*无凸块 `Cu-Cu` 混合键合界面*\ `9 um` 间距，逾万根/`mm²`，`0.04 pJ`],
    bg: warm.lighten(82%), c: warm)

  unit(draw, (2.76, 2.94), (7.26, 3.66),
    tiny[*下层成熟节点 `SRAM / I/O` 芯粒*\ 功耗 `15 W`，内置垂直硅通孔 `TSV`],
    bg: okcol.lighten(90%), c: okcol)

  // 微凸块阵列示意 (连接至 2.5D 硅中介层)
  for bx in (0.72, 1.20, 1.68, 2.16, 3.16, 3.96, 4.76, 5.56, 6.36, 6.92) {
    circle((bx, 2.81), radius: 0.07, fill: ink.lighten(30%), stroke: none)
  }

  // 2.5D 硅中介层 Silicon Interposer
  unit(draw, (0.30, 2.06), (7.32, 2.68),
    tiny[*`2.5D` 无源硅中介层（`CoWoS` 亚微米 `RDL` 重布线 + `TSV`）*],
    new: true)

  // 有机封装基板 Package Substrate
  unit(draw, (0.30, 1.34), (7.32, 1.92),
    tiny[*高密度有机封装基板（Package Substrate）与底部焊球*],
    bg: white, c: ink)

  unit(draw, (0.30, 0.18), (7.32, 1.20),
    align(center)[#small[*异构解耦破掩膜版 `858 mm²` 极限，发热核置顶降热阻*]\
      #tiny[`9 um` 混合键合密度增 `25` 倍，计算核置顶峰值降温 `16.1 ℃`]],
    bg: white, c: okcol)

  // 右栏 [7.88, 14.15] 开放 UCIe 协议栈与 KGD 良率保障
  rect((7.88, 0), (14.15, 6.35), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((11.01, 6.04), anchor: "center", [*开放 UCIe 协议栈与 KGD 测试*])

  unit(draw, (8.12, 4.66), (13.91, 5.72),
    align(center)[#small[*顶层 协议层（Protocol Layer）*]\
      #tiny[原生映射 `PCIe`、`CXL` 一致性与定制流协议]],
    bg: white, c: accent)

  line((11.01, 4.66), (11.01, 4.36), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (8.12, 3.30), (13.91, 4.34),
    align(center)[#small[*中层 裸片间适配器（D2D Adapter）*]\
      #tiny[链路状态协商、`CRC` 校验与微秒级硬件重传]],
    new: true)

  line((11.01, 3.30), (11.01, 3.00), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (8.12, 1.72), (13.91, 2.98),
    align(center)[#small[*底层 物理层（UCIe PHY）*]\
      #tiny[低摆幅时钟转发并行收发（`0.25~0.50 pJ/bit`）\
      内置*冗余车道修复（Lane Repair）*自愈断路]],
    bg: okcol.lighten(91%), c: okcol)

  unit(draw, (8.12, 0.18), (13.91, 1.54),
    align(center)[#small[*已知良好裸片（`KGD`）入封测试闭环*]\
      #tiny[封装不可逆，$Y_"pkg" = Y_"asm" product Y_"KGD,i"$；靠微探针、\
      内建自测试（`BIST`）与 `IEEE 1838` 扫描链严筛]],
    bg: warn.lighten(92%), c: warn)
})
