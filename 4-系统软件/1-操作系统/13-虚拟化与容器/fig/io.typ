// 第 3 步：输入输出的四条路。蓝色方框是数据路径上还要经过监控器的那一段，
// 绿色是硬件自己接管的那一段；越往下，陷出越少而隔离与共享越依赖设备自身。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let rows = (
    ([全模拟], [客户机原有的驱动], [监控器截获每次\ 寄存器读写], true, [客户机不用改，\ 每次寄存器访问一次陷出]),
    ([半虚拟化], [客户机装 virtio 驱动], [监控器取走\ 整批请求], true, [一批请求通知一次，\ 客户机要知道自己在虚拟机里]),
    ([直通], [客户机原有的驱动], [IOMMU 限住\ 设备的 DMA], false, [输入输出不经过监控器，\ 一台设备只能给一台客户机]),
    ([单根多功能], [客户机原有的驱动], [设备分出的\ 一个虚拟功能], false, [复用由设备自己做，\ 迁移和超售都难做]),
  )
  for (i, (name, left, mid, soft, note)) in rows.enumerate() {
    let y = 3.3 - i * 0.95
    content((1.35, y + 0.31), anchor: "east", small(name))
    unit(draw, (1.5, y), (3.7, y + 0.62), tiny(left))
    unit(draw, (4.3, y), (6.3, y + 0.62), tiny(mid), col: if soft { accent } else { good },
      bg: if soft { accent.lighten(85%) } else { good.lighten(85%) })
    unit(draw, (6.9, y), (8.3, y + 0.62), tiny[真实设备])
    line((3.7, y + 0.31), (4.3, y + 0.31), stroke: 0.8pt + ink, mark: arrow(ink))
    line((6.3, y + 0.31), (6.9, y + 0.31), stroke: 0.8pt + ink, mark: arrow(ink))
    content((8.5, y + 0.31), anchor: "west", tiny(note))
  }
})
