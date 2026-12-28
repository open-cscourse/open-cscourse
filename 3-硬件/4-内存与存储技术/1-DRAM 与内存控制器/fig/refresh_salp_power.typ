// DRAM 温度依赖刷新与分级保持刷新、子阵列级并行（SALP）及低功耗状态转换图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.40
  let gap = 0.40
  let W = 3 * bw + 2 * gap  // 14.00 cm

  // 左列：温度漏电与分级保持刷新
  let x0 = 0.0
  rect((x0, 0.15), (x0 + bw, 6.20), radius: 0.12, stroke: 0.85pt + warn, fill: warn.lighten(96%))
  content((x0 + bw / 2, 5.86), anchor: "center", text(fill: warn)[*一、漏电刷新与分级保持*])

  unit(draw, (x0 + 0.15, 3.42), (x0 + bw - 0.15, 5.50),
    tiny[*温度与容量放大的刷新代价*\ 晶体管漏电导致电容电荷流失\ 常温保持 `64 ms`（间隔 `7.8 us`）\ 超 `85 °C` 漏电倍增缩至 `3.9 us`\ 容量增大令行数与 `tRFC` 齐升\ 刷新期间暂停目标体正常读写],
    bg: white, c: warn, w: 0.78pt)

  line((x0 + bw / 2, 3.42), (x0 + bw / 2, 2.95), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (x0 + 0.15, 0.38), (x0 + bw - 0.15, 2.95),
    tiny[*按需分级刷新（RAIDR 机理）*\ 逾 `99.9%` 单元保持超 `256 ms`\ 仅极少数弱行需 `64 ms` 高频刷\ 用紧凑布隆过滤器记录弱行集\ 弱行保原频，强行降频四倍刷\ 消除逾七成刷新并回收带宽功耗],
    bg: okcol.lighten(92%), c: okcol, w: 0.8pt)

  // 中列：延迟缩放瓶颈与子阵列级并行 SALP
  let x1 = bw + gap
  rect((x1, 0.15), (x1 + bw, 6.20), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((x1 + bw / 2, 5.86), anchor: "center", text(fill: accent)[*二、延迟瓶颈与子阵列并行*])

  unit(draw, (x1 + 0.15, 3.42), (x1 + bw - 0.15, 5.50),
    tiny[*延迟远慢于容量带宽的根源*\ 二十年容量与带宽提升逾百倍\ 激活与周期延迟却几乎未缩短\ 长局部位线挂数百单元电容大\ 控成本限制放大器阵列切分度\ 行冲突串行等 `PRE` 成主要瓶颈],
    bg: white, c: ink, w: 0.78pt)

  line((x1 + bw / 2, 3.42), (x1 + bw / 2, 2.95), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (x1 + 0.15, 0.38), (x1 + bw - 0.15, 2.95),
    tiny[*子阵列级并行（SALP）结构*\ 单体内含数十独立局部放大器\ 解耦各子阵列预充电控制逻辑\ 子阵列甲发 `PRE` 恢复位线时\ 子阵列乙并行发 `ACT` 开新行\ 流水复用全局位线减冲突延迟],
    new: true, w: 0.82pt)

  // 右列：能耗构成与智能低功耗状态机
  let x2 = 2 * (bw + gap)
  rect((x2, 0.15), (x2 + bw, 6.20), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((x2 + bw / 2, 5.86), anchor: "center", [*三、能耗构成与智能控能*])

  unit(draw, (x2 + 0.15, 3.42), (x2 + bw - 0.15, 5.50),
    tiny[*主存四大能耗来源*\ 1. 行激活与预充电拉动大电容\ 2. 列读写突发驱动片外数据线\ 3. 行缓冲长开时待机背景漏电\ 4. 空闲期持续发生的周期刷新\ 服务器内存常占整机功耗三成],
    bg: white, c: ink, w: 0.78pt)

  line((x2 + bw / 2, 3.42), (x2 + bw / 2, 2.95), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (x2 + 0.15, 0.38), (x2 + bw - 0.15, 2.95),
    tiny[*多级掉电态与智能调频策略*\ *活跃态*，零唤醒延迟背景功耗高\ *掉电态*，关输入缓冲纳秒级唤醒\ *自刷新*，关外部时钟片内保数据\ 依访存间隙自适应关闭空闲行\ 结合动态调压调频平衡能效延迟],
    bg: white, c: accent, w: 0.8pt)
})
