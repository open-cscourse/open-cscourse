// 9.2.4 传统主机全量搬运瓶颈对比 HBM 近内存（GRIM-Filter）与固态盘存储内过滤（GenStore）架构图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.10

  // 泳道 1 传统主机全量搬运路径
  unit(draw, (0, 4.46), (W, 5.94),
    align(center)[#text(fill: warn)[*路径一 传统主机或纯算力加速卡路径（受阿姆达尔定律与外部 PCIe 及主存带宽墙双重封顶）*]\
      #tiny[多通道 NAND 闪存 `300 GiB` 原始读段经 SSD 控制器、外部 PCIe 总线（约 `6 GiB/s`）与主存通道全量搬入主机或加速卡\
      总线搬运耗能占整机六成以上，逾 `90%` 被搬入的候选片段在数纳秒位过滤后当场丢弃，纯将动态规划提速百倍端到端仅快 `1.66` 倍]],
    bg: warn.lighten(93%), c: warn, w: 0.85pt)

  // 泳道 2 近内存 HBM 逻辑层过滤
  unit(draw, (0, 2.74), (W, 4.22),
    align(center)[#text(fill: accent)[*路径二 三维堆叠 HBM 逻辑层近内存过滤（PIM / GRIM-Filter，衔接 3.4.3 近数据处理）*]\
      #tiny[将参考基因组划为连续窗口，把短串存在性位向量常驻 HBM 存储栈内，由紧贴存储体的底层逻辑裸片（Logic Die）原位并发扫描\
      直接享用较外部内存通道高数倍的栈内带宽与极低位传输能耗，筛除约九成空候选，仅将少量高分窗口坐标送交主机执行动态规划]],
    bg: accent.lighten(92%), c: accent, w: 0.85pt)

  // 泳道 3 固态盘存储内原位过滤
  unit(draw, (0, 1.02), (W, 2.50),
    align(center)[#text(fill: safe)[*路径三 固态盘存储内原位过滤（ISP / GenStore，在数据离开闪存封装前截断无效流量）*]\
      #tiny[利用 NVMe SSD 内部十余路 NAND 闪存通道高达 `24 GiB/s` 级的聚合带宽与盘内轻量逻辑，原位流式识别精确匹配读段并筛除无匹配离群读段\
      高达 `80%` 至 `90%` 读段免穿 PCIe 总线与主机 DRAM，配合近内存与脉动阵列达成 `14.35` 倍端到端加速与 `8.85` 倍整机能耗下降]],
    bg: safe.lighten(92%), c: safe, w: 0.85pt)

  // 底部适用边界准则条
  unit(draw, (0, 0.06), (W, 0.82),
    align(center)[#tiny[*近存储卸载普遍工程判据* 仅对数据体量巨大、单字节判断逻辑极简且淘汰率极高的过滤扫描收益显著，全局随机跳转与复杂回溯仍归主机或专用阵列]],
    bg: gold.lighten(91%), c: gold, w: 0.75pt)
})
