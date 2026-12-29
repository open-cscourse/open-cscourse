#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left panel: Heterogeneous Process Decoupling
  rect((0, 0), (8.0, 7.4), radius: 0.15, fill: grey, stroke: 0.75pt + ink.lighten(40%))
  content((4.0, 7.00), anchor: "center", [异构工艺解耦集成])

  box_node(draw, (0.5, 4.55), (7.5, 6.40),
    small[3 nm / 4 nm 核心计算芯粒\ #tiny[高密度数字逻辑获先进微缩收益]],
    bg: bad.lighten(90%), c: bad)

  line((2.2, 4.55), (2.2, 3.65), stroke: 0.9pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.65))
  line((5.8, 4.55), (5.8, 3.65), stroke: 0.9pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.65))
  content((4.0, 4.10), anchor: "center", tiny(text(fill: accent)[UCIe 裸片间互连]))

  box_node(draw, (0.4, 1.80), (3.85, 3.62),
    small[6~12 nm I/O 芯粒\ #tiny[SerDes 与内存控制]],
    bg: accent.lighten(90%), c: accent)

  box_node(draw, (4.15, 1.80), (7.6, 3.62),
    small[成熟节点缓存芯粒\ #tiny[大容量高良率 SRAM]],
    bg: okcol.lighten(90%), c: okcol)

  box_node(draw, (0.4, 0.35), (7.6, 1.45),
    tiny[跨代工厂与跨工艺芯粒封装拼装为单一系统],
    bg: white, c: ink)

  // Right panel: Open UCIe 3-Layer Stack & KGD Testing
  rect((8.4, 0), (17.6, 7.4), radius: 0.15, fill: grey, stroke: 0.75pt + ink.lighten(40%))
  content((13.0, 7.00), anchor: "center", [UCIe 三层协议栈与良率自愈])

  box_node(draw, (8.8, 5.25), (17.2, 6.45),
    small[协议层：映射 PCIe、CXL 一致性与流协议],
    bg: white, c: accent)

  line((13.0, 5.25), (13.0, 4.78), stroke: 0.85pt + accent, mark: arrow(accent))

  box_node(draw, (8.8, 3.55), (17.2, 4.75),
    small[裸片间适配器：状态协商、CRC 与硬件重传],
    bg: accent.lighten(90%), c: accent)

  line((13.0, 3.55), (13.0, 3.08), stroke: 0.85pt + accent, mark: arrow(accent))

  box_node(draw, (8.8, 1.80), (17.2, 3.05),
    small[物理层 PHY：低摆幅时钟转发 + 车道修复],
    bg: okcol.lighten(91%), c: okcol)

  box_node(draw, (8.8, 0.35), (17.2, 1.50),
    tiny[BIST 自测试 + IEEE 1838 扫描链筛选 KGD 良片],
    bg: warm.lighten(88%), c: warm)
})
