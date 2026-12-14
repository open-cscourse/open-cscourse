// 第 6 步：多卡互连的两种组织。左边是 DGX-1 的混合立方网格，每块 P100 只有 4 条链路，
// 跨组通信要经别的卡中转；右边是交换机全互联，任意两卡之间只有一跳。数字取自
// 英伟达 Pascal、Volta、Ampere 架构白皮书与 Grace Hopper 白皮书。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let gpu(x, y, i, new) = {
    circle((x, y), radius: 0.3, stroke: 0.8pt + if new { accent } else { ink },
      fill: if new { accent.lighten(86%) } else { grey })
    content((x, y), tiny[#i])
  }
  // 左：混合立方网格
  content((2.0, 4.5), anchor: "south", small[每卡 4 条链路，没有交换机])
  let pos = ((0.4, 3.6), (1.9, 3.6), (0.4, 2.3), (1.9, 2.3),
    (2.5, 4.0), (4.0, 4.0), (2.5, 2.7), (4.0, 2.7))
  let edge = ((0, 1), (2, 3), (0, 2), (1, 3), (4, 5), (6, 7), (4, 6), (5, 7),
    (0, 4), (1, 5), (2, 6), (3, 7))
  for (a, b) in edge {
    line(pos.at(a), pos.at(b), stroke: 0.6pt + luma(130))
  }
  for (i, p) in pos.enumerate() { gpu(p.at(0), p.at(1), i, false) }
  line(pos.at(0), pos.at(7), stroke: (paint: warn, thickness: 1pt, dash: "dashed"))
  content((2.2, 1.95), anchor: "north", tiny(text(fill: warn)[0 号到 7 号之间没有直连链路，要经别的卡中转]))
  content((0.0, 1.55), anchor: "north-west", small[
    两组各四卡，组内全连接、组间立方连接。\
    任意两卡之间的带宽受限于它们之间有几条链路。])
  // 右：交换机全互联
  let ox = 6.2
  content((ox + 2.4, 4.5), anchor: "south", small[每卡的链路分散接到几颗交换机上])
  for i in range(8) { gpu(ox + 0.35 + i * 0.6, 4.0, i, true) }
  for s in range(3) {
    unit(draw, (ox + 0.4 + s * 1.5, 2.5), (ox + 1.7 + s * 1.5, 2.95), tiny[交换机], new: true)
    for i in range(8) {
      line((ox + 0.35 + i * 0.6, 3.7), (ox + 1.05 + s * 1.5, 2.95), stroke: 0.25pt + accent.lighten(30%))
    }
  }
  content((ox + 0.0, 2.3), anchor: "north-west", small[
    任意两卡之间只有一跳，带宽与对方是谁无关；\
    交换机内部是一块交叉开关，按物理地址路由，\
    对程序呈现成一块更大的显存。])
  content((0, 0.7), anchor: "north-west", small[
    A100 每卡 12 条第三代链路，每条每方向 25 GB/s，合计 600 GB/s；\
    同一块卡的 HBM2 是 1555 GB/s，而 PCIe 4.0 ×16 每方向只有 31.5 GB/s。\
    互连要单独做一套，正是因为中间这一级不能掉到最后一级上去。])
})
