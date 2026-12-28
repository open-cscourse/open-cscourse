// 3.4.2 FTL 异地更新与垃圾回收写放大、ZNS 分区接口及 LDPC 纠错图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏外框 (0 .. 6.95)
  rect((0, 0), (6.95, 6.30), radius: 0.12, fill: grey.lighten(60%), stroke: 0.8pt + ink)
  content((3.47, 5.96), anchor: "center", [*页级 FTL 异地更新与垃圾回收写放大*])

  // L2P 映射表
  unit(draw, (0.25, 3.40), (2.46, 5.55),
    tiny[*页映射表 `L2P`* \
      `LBA 0 -> B1,P1` \
      `LBA 1 -> B0,P2` \
      `LBA 2 -> 已删` \
      覆写仅改指针 \
      旧页标记失效],
    new: true, w: 0.8pt)

  // 脏块 B0 (待回收 Victim Block)
  rect((2.68, 3.35), (4.68, 5.55), radius: 0.08, fill: white, stroke: 0.8pt + warn)
  content((3.68, 5.32), anchor: "center", tiny(text(fill: warn)[*脏块 `B0` (待回收)*]))
  unit(draw, (2.82, 4.72), (4.54, 5.10), tiny[`P0` 旧版失效], bg: grey, c: ink.lighten(40%), w: 0.55pt)
  unit(draw, (2.82, 4.28), (4.54, 4.66), tiny[`P1` 旧版失效], bg: grey, c: ink.lighten(40%), w: 0.55pt)
  unit(draw, (2.82, 3.84), (4.54, 4.22), tiny[*`P2` 残存有效*], bg: okcol.lighten(86%), c: okcol, w: 0.65pt)
  unit(draw, (2.82, 3.42), (4.54, 3.78), tiny[`P3` `TRIM` 失效], bg: grey, c: ink.lighten(40%), w: 0.55pt)

  // 新活跃块 B1
  rect((4.92, 3.35), (6.72, 5.55), radius: 0.08, fill: white, stroke: 0.8pt + accent)
  content((5.82, 5.32), anchor: "center", tiny(text(fill: accent)[*空闲块 `B1`*]))
  unit(draw, (5.04, 4.72), (6.60, 5.10), tiny[*`P0` 搬移有效*], bg: okcol.lighten(86%), c: okcol, w: 0.65pt)
  unit(draw, (5.04, 4.28), (6.60, 4.66), tiny[*`P1` 主机新写*], new: true, w: 0.65pt)
  unit(draw, (5.04, 3.84), (6.60, 4.22), tiny[`P2` 空白空闲], bg: white, c: ink.lighten(50%), w: 0.55pt)
  unit(draw, (5.04, 3.42), (6.60, 3.78), tiny[`P3` 空白空闲], bg: white, c: ink.lighten(50%), w: 0.55pt)

  // 有效页搬移箭头
  line((4.56, 4.03), (5.04, 4.91), stroke: 0.9pt + okcol, mark: arrow(okcol))

  // 左下 GC 流程与 WAF / TRIM 框
  unit(draw, (0.25, 1.70), (6.72, 3.12),
    tiny[*贪心垃圾回收闭环与写放大系数 (`WAF`)* \
      挑有效页最少的块 `B0`，抄走有效页 `P2` 后整块擦除 \
      $"WAF" = ("主机写页" + "GC 搬移写页") / "主机写页" >= 1$],
    bg: warn.lighten(92%), c: warn, w: 0.75pt)

  unit(draw, (0.25, 0.20), (6.72, 1.52),
    tiny[*预留空间 (`OP`)、磨损均衡与主机 `TRIM` 协同* \
      删文件时下发 `TRIM` 标死 `P3`，免除无效搬移 \
      动静态磨损均衡共同摊平全盘各块擦写计数],
    new: false, w: 0.75pt)

  // 右栏外框 (7.25 .. 14.20)
  rect((7.25, 0), (14.20, 6.30), radius: 0.12, fill: grey.lighten(60%), stroke: 0.8pt + ink)
  content((10.72, 5.96), anchor: "center", [*ZNS 分区接口解耦与闪存退化纠错机制*])

  // 右上 传统块接口 vs ZNS 分区命名空间
  unit(draw, (7.48, 3.30), (10.60, 5.58),
    tiny[#text(fill: warn)[*传统块接口双重写放大*] \
      上层 `LSM-tree` 追加合并 \
      叠加页映射黑盒 `FTL` \
      多流混放触发设备 `GC` \
      耗费数 `GiB` 板载 `DRAM` \
      产生不可控尾延迟尖峰],
    bg: warn.lighten(92%), c: warn, w: 0.75pt)

  unit(draw, (10.85, 3.30), (13.98, 5.58),
    tiny[#text(fill: okcol)[*`NVMe ZNS` 分区接口*] \
      导出擦除块对齐 `Zone` \
      强制分区内纯顺序追加 \
      主机按生命周期分流 \
      免除大页表与设备 `GC` \
      写放大趋近理论下界 `1.0`],
    bg: okcol.lighten(90%), c: okcol, w: 0.8pt)

  // 右下 物理退化与 LDPC 软硬判决分层纠错
  rect((7.48, 0.22), (13.98, 3.12), radius: 0.10, fill: white, stroke: 0.75pt + accent)
  content((10.73, 2.86), anchor: "center", small(text(fill: accent)[*三大物理误码源与 `LDPC` 软硬判决分层译码*]))

  unit(draw, (7.66, 1.65), (13.80, 2.58),
    tiny[*1. `P/E` 氧化层陷阱累积* #h(5pt) *2. 同块读干扰 ($V_"th"$ 右移)* \
      *3. 高温静置电荷泄漏 ($V_"th"$ 左移)*，致相邻电压态交叠],
    new: false, w: 0.65pt)

  unit(draw, (7.66, 0.36), (10.58, 1.48),
    tiny[*首层硬判决快读* \ 单次默认参考电压采样 \ 轻度误码一次快速纠清],
    new: true, w: 0.7pt)
  unit(draw, (10.88, 0.36), (13.80, 1.48),
    tiny[*次层软判决深纠* \ 交叠区多次微调电压 \ 提取置信度迭代译码],
    bg: okcol.lighten(90%), c: okcol, w: 0.7pt)
  line((10.60, 0.92), (10.86, 0.92), stroke: 0.8pt + accent, mark: arrow(accent))
})
