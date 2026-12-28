// 数据中心 Clos 脊叶胖树拓扑、ECMP 大象流碰撞与 TCP Incast / DCTCP 拥塞治理图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 左栏 传统三层超订树 vs Clos 脊叶全对分拓扑与大象流哈希碰撞
  rect((0, 0.10), (6.95, 6.45), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(60%))
  content((3.47, 6.12), anchor: "center", [*从三层超订树到 Clos 脊叶全对分网络*])

  unit(draw, (0.26, 4.65), (6.68, 5.75),
    tiny[*传统园区三层树形架构（南北向主导，根部带宽超订）*\
      接入 -> 汇聚 -> 核心逐级收敛 `4:1` 至 `20:1`\
      跨机柜东西向流量占比超 `75%` 时汇聚核心沦为严重瓶颈],
    bg: warn.lighten(92%), c: warn, w: 0.80pt)

  content((3.47, 4.35), anchor: "center", tiny(text(fill: accent)[*两层脊叶（Spine-Leaf）1:1 全对分无阻塞 Clos 拓扑*]))

  // 3 台 Spine 交换机
  let sw_w = 1.85
  for (i, lbl) in ((0, [*脊 S1*\ 碰撞拥塞]), (1, [*脊 S2*\ 轻载空闲]), (2, [*脊 S3*\ 轻载空闲])) {
    let sx = 0.35 + i * 2.18
    let is_hot = i == 0
    unit(draw, (sx, 3.22), (sx + sw_w, 4.08),
      tiny(lbl),
      bg: if is_hot { warn.lighten(88%) } else { white },
      c: if is_hot { warn } else { accent }, w: 0.82pt)
  }

  // 3 台 Leaf 机顶（ToR）交换机
  for (i, lbl) in ((0, [*叶 L1（ToR）*\ 发两条 100G 流]), (1, [*叶 L2（ToR）*\ 全交叉上联]), (2, [*叶 L3（ToR）*\ 收两条大象流])) {
    let lx = 0.35 + i * 2.18
    unit(draw, (lx, 1.55), (lx + sw_w, 2.42),
      tiny(lbl),
      new: true, w: 0.82pt)
  }

  // 全交叉脊叶连线，突出 L1->S1->L3 两条大象流碰撞
  for i in range(3) {
    for j in range(3) {
      let sx = 0.35 + i * 2.18 + sw_w / 2
      let lx = 0.35 + j * 2.18 + sw_w / 2
      let hot = (i == 0 and (j == 0 or j == 2))
      line((lx, 2.44), (sx, 3.20),
        stroke: if hot { 1.35pt + warn } else { 0.65pt + ink.lighten(35%) })
    }
  }

  unit(draw, (0.26, 0.28), (6.68, 1.34),
    tiny[*ECMP 大象流静态哈希碰撞与自适应选路*\
      两条 `100G` 大象流五元组哈希同落脊 `S1` 致吞吐各跌半\
      借 Flowlet 微突发切分、包喷洒或队列感知自适应路由破局],
    bg: white, c: ink, w: 0.78pt)

  // 右栏 TCP Incast 浅缓冲崩溃与 DCTCP ECN 按比例平滑缩窗
  rect((7.20, 0.10), (W, 6.45), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((10.70, 6.12), anchor: "center", text(fill: accent)[*TCP Incast 微突发崩溃与 DCTCP 治理*])

  // 扇入示意 N 台工作节点 -> 浅缓冲叶交换机 -> 1 台聚合节点
  for (i, yv) in ((0, 5.18), (1, 4.46), (2, 3.74)) {
    let idx = i + 1
    unit(draw, (7.45, yv), (9.05, yv + 0.56),
      tiny[*工作节点 #idx*], bg: white, c: ink, w: 0.75pt)
    line((9.08, yv + 0.28), (9.58, 4.74), stroke: 0.82pt + warn, mark: arrow(warn))
  }

  unit(draw, (9.62, 3.85), (11.98, 5.62),
    tiny[*叶交换机浅缓冲*\ 片上共享 SRAM\ 同步扇入瞬时满溢\ 超过浅阈值 $K$\ 即标 ECN `CE`],
    bg: warn.lighten(90%), c: warn, w: 0.85pt)

  line((12.01, 4.74), (12.46, 4.74), stroke: 0.90pt + accent, mark: arrow(accent))

  unit(draw, (12.50, 4.08), (13.96, 5.40),
    tiny[*聚合节点*\ 等最慢分片\ 木桶尾延迟],
    new: true, w: 0.85pt)

  unit(draw, (7.45, 2.08), (13.96, 3.52),
    tiny[*Incast 病灶与传统 TCP 二值腰斩困境*\
      $N$ 台节点同步回包打爆浅队列，整窗丢失触发毫秒级 `RTO` 罚站\
      传统 TCP 见拥塞即粗暴减半 $"cwnd" / 2$，深队列高延迟与排空低吞吐两难],
    bg: white, c: warn, w: 0.78pt)

  unit(draw, (7.45, 0.28), (13.96, 1.88),
    tiny[*DCTCP 精细多比特反馈（稳住微秒级浅队列 + 满吞吐）*\
      1. 队列刚超极浅阈值 $K$ 即打 `CE` 标记，免等缓冲溢出丢包\
      2. 统计每轮标记占比 $F$，平滑更新 $alpha <- (1 - g) alpha + g F$\
      3. 按拥塞程度比例微调 $"cwnd" <- "cwnd"(1 - alpha / 2)$，留足空闲缓冲抗突发],
    new: true, w: 0.88pt)
})
