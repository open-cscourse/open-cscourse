// 8.3.1 WAL + ARIES 三阶段崩溃恢复时间轴以及 B+ 树对比 LSM-Tree 读写路径图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 上半部 WAL 铁律与 ARIES 三阶段恢复时间轴 (x: 0.0 .. 14.20, y: 3.85 .. 7.45)
  rect((0.0, 3.85), (14.20, 7.45), radius: 0.12, fill: soft, stroke: 0.8pt + amb)
  content((7.10, 7.12), anchor: "center", text(weight: "bold", fill: amb, [Steal/No-Force 预写式日志（WAL）与 ARIES 三阶段崩溃恢复闭环]))

  // 左侧 WAL 两条写序不变量 (x: 0.22 .. 4.35)
  unit(draw, (0.22, 5.56), (4.35, 6.76), bg: white, c: amb, [
    #tiny[*Undo 先日志铁律（Steal）*\ 未提交脏页被换出落盘前\ 含旧值前像的日志须先刷盘]
  ])
  unit(draw, (0.22, 4.10), (4.35, 5.34), bg: amb.lighten(92%), c: amb, [
    #tiny[*提交刷日志铁律（No-Force）*\ 脏数据页免于同步刷盘\ 仅顺序刷盘 `COMMIT` 日志]
  ])

  // 右侧 ARIES 日志时间轴与三阶段箭头 (x: 4.58 .. 13.98)
  unit(draw, (4.60, 5.95), (6.36, 6.76), bg: white, c: ink, [
    #tiny[`LSN 10`\ 最小 `recLSN`]
  ])
  unit(draw, (6.48, 5.95), (8.36, 6.76), bg: accent.lighten(90%), c: accent, [
    #tiny[`LSN 25` 检查点\ 记 `ATT` 与 `DPT`]
  ])
  unit(draw, (8.48, 5.95), (10.30, 6.76), bg: okc.lighten(90%), c: okc, [
    #tiny[`LSN 40`\ `T1 COMMIT`]
  ])
  unit(draw, (10.42, 5.95), (12.24, 6.76), bg: warn.lighten(90%), c: warn, [
    #tiny[`LSN 55`\ `T2 UPDATE`]
  ])
  unit(draw, (12.36, 5.95), (13.98, 6.76), bg: warn, c: warn, [
    #text(fill: white, size: 6.6pt)[*突然掉电*\ 内存池清空]
  ])

  // 1 Analysis
  content((9.75, 5.66), anchor: "center", tiny[*1. 分析阶段*（自检查点扫至日志尾，定出输家 `T2` 与起点 `recLSN=10`）])
  line((7.42, 5.42), (12.24, 5.42), stroke: 1.1pt + accent, mark: arrow(accent))

  // 2 Redo
  content((9.30, 5.02), anchor: "center", tiny[*2. 重做阶段*（自最小 `recLSN` 正向重演历史，当盘面 `pageLSN < LSN` 时补写）])
  line((5.48, 4.78), (12.24, 4.78), stroke: 1.1pt + okc, mark: arrow(okc))

  // 3 Undo
  content((9.30, 4.38), anchor: "center", tiny[*3. 撤销阶段*（自尾逆向回滚未提交输家 `T2`，写 `CLR` 补偿日志保幂等）])
  line((12.24, 4.14), (5.48, 4.14), stroke: 1.1pt + warn, mark: arrow(warn))

  // 下半左栏 B+ 树原地更新存储引擎 (x: 0.0 .. 6.92, y: 0.0 .. 3.58)
  rect((0.0, 0.0), (6.92, 3.58), radius: 0.12, fill: soft, stroke: 0.8pt + accent)
  content((3.46, 3.26), anchor: "center", text(weight: "bold", fill: accent, [读优原地更新架构 B+ 树引擎]))

  unit(draw, (0.50, 2.38), (6.42, 2.96), bg: accent.lighten(90%), c: accent, [
    #tiny[*高扇出内部路由页*（常驻内存缓冲池，树高 `3` 至 `4` 层）]
  ])
  unit(draw, (0.22, 1.32), (2.18, 2.04), bg: white, c: accent, [
    #tiny[`16 KiB` 叶子页\ `[k1..k30]`]
  ])
  unit(draw, (2.48, 1.32), (4.44, 2.04), bg: warn.lighten(90%), c: warn, [
    #tiny[*原地随机改写*\ 满页触发分裂]
  ])
  unit(draw, (4.74, 1.32), (6.70, 2.04), bg: white, c: accent, [
    #tiny[`16 KiB` 叶子页\ `[k61..k90]`]
  ])

  line((2.50, 2.38), (1.20, 2.04), stroke: 0.75pt + accent, mark: arrow(accent))
  line((3.46, 2.38), (3.46, 2.04), stroke: 0.75pt + warn, mark: arrow(warn))
  line((4.42, 2.38), (5.72, 2.04), stroke: 0.75pt + accent, mark: arrow(accent))
  line((2.18, 1.68), (2.48, 1.68), stroke: 0.65pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.55))
  line((4.44, 1.68), (4.74, 1.68), stroke: 0.65pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.55))

  unit(draw, (0.22, 0.20), (6.70, 1.12), bg: white, c: ink, [
    #tiny[*读写特征* 点查至多 `1` 次随机读盘，叶子链表适配范围扫描\ 随机改百字节记录也须刷 `16 KiB` 脏页，叠加闪存块写放大]
  ])

  // 下半右栏 LSM-Tree 追加合并存储引擎 (x: 7.22 .. 14.20, y: 0.0 .. 3.58)
  rect((7.22, 0.0), (14.20, 3.58), radius: 0.12, fill: soft, stroke: 0.8pt + okc)
  content((10.71, 3.26), anchor: "center", text(weight: "bold", fill: okc, [写优追加合并架构 LSM-Tree 引擎]))

  unit(draw, (7.42, 2.30), (10.55, 2.96), bg: okc.lighten(90%), c: okc, [
    #tiny[*内存 `MemTable` 跳表*\ 写入与墓碑先追加 `WAL`]
  ])
  unit(draw, (10.75, 2.30), (13.98, 2.96), bg: purp.lighten(92%), c: purp, [
    #tiny[*每文件布隆过滤器*\ `10 bit/键` 剪枝空查]
  ])

  unit(draw, (7.42, 1.66), (11.15, 2.10), bg: white, c: okc, [
    #tiny[`L0` 冻结整块顺序刷盘 `SSTable`]
  ])
  unit(draw, (7.42, 1.14), (12.55, 1.56), bg: white, c: okc, [
    #tiny[`L1` 后台归并去重（键区间无重叠）]
  ])
  unit(draw, (7.42, 0.62), (13.98, 1.04), bg: okc.lighten(93%), c: okc, [
    #tiny[`L2..Lk` 容量按 $T=10$ 递增，全盘纯顺序大流写入]
  ])

  line((8.98, 2.30), (8.98, 2.10), stroke: 0.75pt + okc, mark: arrow(okc))
  line((11.85, 2.10), (11.85, 1.56), stroke: 0.75pt + amb, mark: arrow(amb))
  content((13.05, 1.85), tiny[*后台 `Compaction`*])

  unit(draw, (7.42, 0.14), (13.98, 0.54), bg: white, c: ink, [
    #tiny[*RUM 权衡* 随机写转顺序写，用归并写放大与布隆内存换高写吞吐]
  ])
})
