// 新型非易失存储单元物理机制对比与 DRAM + NVM 异构混合内存两种架构。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左栏标题 (0 .. 6.80)
  rect((0, 0), (6.80, 6.20), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.40, 5.90), anchor: "center", text(fill: accent)[*新型非易失存储器（NVM）物理态*])

  // PCM
  unit(draw, (0.22, 4.35), (6.58, 5.58),
    align(center)[*相变存储器（PCM，硫系化合物 GST）*\
      #tiny[Set 中温长脉冲退火形成低阻有序晶态（逻辑 1）\ Reset 高温短脉冲熔融骤冷成高阻非晶态（逻辑 0）]],
    new: true, w: 0.8pt)

  // STT / SOT-MRAM
  unit(draw, (0.22, 2.95), (6.58, 4.18),
    align(center)[*磁阻存储器（STT / SOT-MRAM，磁隧道结 MTJ）*\
      #tiny[自由层与参考层磁化平行呈低隧穿电阻，反平行呈高阻\ SOT 三端结构读写分离，兼具纳秒级写速与逾 $10^(12)$ 耐久]],
    bg: white, c: ink, w: 0.8pt)

  // ReRAM / FeRAM
  unit(draw, (0.22, 1.55), (6.58, 2.78),
    align(center)[*阻变与铁电存储器（ReRAM / FeRAM）*\
      #tiny[ReRAM 靠氧化物氧空位导电细丝导通与断裂切换高低阻\ FeRAM 凭铁电晶格剩余极化翻转存数，支持交叉高密阵列]],
    new: true, w: 0.8pt)

  // 共性读写不对称提示
  unit(draw, (0.22, 0.20), (6.58, 1.35),
    align(center)[#text(fill: warn)[*字节编址共性与读写不对称挑战*]\
      #tiny[读延迟接近 DRAM（50 至 150 ns），写慢且写功耗高\ 有限写耐久（$10^7$ 至 $10^9$）需控制器差分翻转写与磨损均衡]],
    bg: warn.lighten(92%), c: warn, w: 0.8pt)

  // 右栏 (7.10 .. 14.20)
  rect((7.10, 0), (W, 6.20), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.65, 5.90), anchor: "center", text(fill: accent)[*DRAM 与 NVM 异构混合内存架构*])

  // 模式 A 硬件透明缓存
  rect((7.30, 3.25), (14.00, 5.58), radius: 0.10, fill: white, stroke: 0.75pt + accent)
  content((10.65, 5.32), anchor: "center", small(text(fill: accent)[*模式一、DRAM 作硬件透明片外缓存*]))
  unit(draw, (7.48, 4.18), (9.18, 4.98), tiny[*CPU 核心*\ 末级缓存], bg: grey, w: 0.75pt)
  unit(draw, (9.62, 4.18), (11.58, 4.98), tiny[*DRAM 缓存*\ 存标签与热块], new: true, w: 0.75pt)
  unit(draw, (12.02, 4.18), (13.82, 4.98), tiny[*NVM 主存*\ 全量地址空间], bg: okcol.lighten(90%), c: okcol, w: 0.75pt)
  line((9.18, 4.58), (9.62, 4.58), stroke: 0.8pt + ink, mark: arrow(ink))
  line((11.58, 4.58), (12.02, 4.58), stroke: 0.8pt + accent, mark: arrow(accent))
  content((10.65, 3.65), anchor: "center",
    tiny[软件零改动透明扩容，吸收高频写磨损\ 未命中需串联查 DRAM 标签与读 NVM，且牺牲可见容量])

  // 模式 B 操作系统页热度分层
  rect((7.30, 0.20), (14.00, 3.05), radius: 0.10, fill: white, stroke: 0.75pt + okcol)
  content((10.65, 2.78), anchor: "center", small(text(fill: okcol)[*模式二、统一平面编址与操作系统冷热页分层*]))
  unit(draw, (7.48, 1.52), (9.28, 2.42), tiny[*CPU 与页表*\ 热度采样监控], bg: grey, w: 0.75pt)
  unit(draw, (9.82, 1.98), (13.82, 2.52), tiny[*快层 NUMA 0（DRAM）* 驻留热页与写密集页], new: true, w: 0.75pt)
  unit(draw, (9.82, 1.24), (13.82, 1.78), tiny[*慢层 NUMA 1（NVM）* 驻留大容量温冷只读页], bg: okcol.lighten(90%), c: okcol, w: 0.75pt)
  line((9.28, 2.15), (9.82, 2.25), stroke: 0.8pt + accent, mark: arrow(accent))
  line((9.28, 1.75), (9.82, 1.51), stroke: 0.8pt + okcol, mark: arrow(okcol))
  line((11.82, 1.78), (11.82, 1.98), stroke: 0.75pt + warn, mark: (start: "stealth", end: "stealth", fill: warn, scale: 0.62))
  content((12.75, 1.88), anchor: "center", tiny(text(fill: warn)[冷热页动态迁移]))
  content((10.65, 0.66), anchor: "center",
    tiny[DRAM 与 NVM 容量全部对系统可见，无标签串联延迟\ 需承担操作系统页表重映射、TLB 击落与整页搬运开销])
})
