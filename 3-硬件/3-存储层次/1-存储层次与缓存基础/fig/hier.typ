// 存储层次：越靠近处理器越小越快越贵，每一层都是下一层的缓存。
#import "common.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let levels = (
    ([寄存器], [约 1 KiB], [不到 1 ns], 0),
    ([L1 缓存], [32 KiB], [2.3 ns], 1),
    ([L2 缓存], [256 KiB], [5.8 ns], 2),
    ([L3 缓存], [数 MiB 以上], [约 10 到 30 ns], 3),
    ([主存（DRAM）], [GiB 级], [约 107 ns], 4),
    ([固态盘], [TB 级], [约 100 μs], 5),
    ([磁盘], [TB 级], [约 10 ms], 6),
  )
  let h = 1.15
  content((-10.2, 0.9), text(weight: "bold")[容量], anchor: "south")
  content((10.2, 0.9), text(weight: "bold")[访问延迟], anchor: "south")
  for (name, cap, lat, i) in levels {
    let y = -i * h
    let w = 1.6 + i * 1.0      // 下面的层更宽，表示容量更大
    let meas = i >= 1 and i <= 4 and i != 3
    rect((-w, y - h + 0.1), (w, y), radius: 0.1, stroke: 0.9pt + ink,
      fill: luma(250 - 11 * i))
    content((0, y - h / 2 + 0.05), name)
    content((-10.2, y - h / 2 + 0.05), cap)
    content((10.2, y - h / 2 + 0.05), text(fill: if meas { accent } else { ink }, lat))
  }
  content((0, -8.8), small[蓝色的延迟是在本书使用的机器上实测的（见本小节最后一步），其余只是量级。])
})
