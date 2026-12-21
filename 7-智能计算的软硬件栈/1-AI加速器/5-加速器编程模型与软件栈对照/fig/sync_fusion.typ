// 同步原语位置（左）与算子融合（右）在统一微切片 Y = ReLU(X W) 上的实测对比（code/prog_sim.c）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((2.8, 3.65), small[*同步位置决定搬运能否藏进计算*])
  let s_rows = (
    ([sync 在计算前], 7552, 54.2, c_ctrl),
    ([sync 在计算后], 5248, 78.0, c_comp),
  )
  for (i, (lbl, cyc, u, col)) in s_rows.enumerate() {
    let y = 2.45 - i * 1.1
    content((1.85, y + 0.28), anchor: "east", tiny(lbl))
    let w = cyc / 8000.0 * 3.1
    rect((2.0, y), (2.0 + w, y + 0.56), fill: col.lighten(30%), stroke: 0.7pt + col)
    content((2.0 + w + 0.14, y + 0.28), anchor: "west", tiny[#cyc 拍（#u%）])
  }
  content((2.8, 0.55), tiny[仅挪动一行同步，耗时缩短 30.5%（加速 1.44 倍）])

  let rx = 7.0
  content((rx + 2.6, 3.65), small[*线性加激活融合的片外流量与耗时*])
  let f_rows = (
    ([非融合两核], 6736, [180 KB], c_ctrl),
    ([融合单核], 5512, [147 KB], c_dma),
  )
  for (i, (lbl, cyc, kb, col)) in f_rows.enumerate() {
    let y = 2.45 - i * 1.1
    content((rx + 1.35, y + 0.28), anchor: "east", tiny(lbl))
    let w = cyc / 8000.0 * 3.1
    rect((rx + 1.5, y), (rx + 1.5 + w, y + 0.56), fill: col.lighten(30%), stroke: 0.7pt + col)
    content((rx + 1.5 + w + 0.14, y + 0.28), anchor: "west", tiny[#cyc 拍，#kb])
  }
  content((rx + 2.6, 0.55), tiny[一次乘加未省，消除中间出片省去 18.2% 流量与耗时])
})
