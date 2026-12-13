// 第 3 步：驱动是一组函数指针。蓝色是这一步新加的那张表。上层代码只认表，不认设备，
// 加一种设备就是加一行，上层一个字也不改；没有这张表就要在上层写一串判断。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(accent)
  let gr = arrow(ink)
  unit(draw, (0, 3.1), (2.9, 4.1), [上层代码\ `devtab[id].write(...)`])
  content((6.4, 4.95), anchor: "south", small(text(fill: accent)[设备表，一行是一个设备的全部行为]))
  let head = ("名字", "种类", "粒度", "read", "write", "ioctl")
  let rows = (
    ("console", "字符", "1 字节", "取字节", "写 THR", "问时钟", "16550 串口"),
    ("disk", "块", "4096 字节", "读一块", "写一块", "问容量", "virtio 块设备"),
    ("null", "字符", "1 字节", "返回 0", "全丢掉", "返回 0", "什么硬件也没有"),
  )
  let xs = (3.8, 5.1, 5.9, 7.1, 8.0, 8.9)
  for (i, h) in head.enumerate() { content((xs.at(i), 4.72), anchor: "west", small(h)) }
  for (i, r) in rows.enumerate() {
    let y = 4.3 - i * 0.55
    rect((3.7, y - 0.23), (9.9, y + 0.23), radius: 0.06,
      stroke: 0.7pt + accent, fill: if i == 1 { accent.lighten(92%) } else { white })
    for j in range(6) { content((xs.at(j), y), anchor: "west", small(r.at(j))) }
    unit(draw, (10.9, y - 0.23), (13.8, y + 0.23), small(r.at(6)))
    line((9.9, y), (10.9, y), stroke: 0.8pt + accent, mark: ar)
  }
  line((2.9, 3.6), (3.35, 3.6), (3.35, 4.3), (3.7, 4.3), stroke: 1pt + ink, mark: gr)
  content((3.0, 2.95), anchor: "north-west", small[查表再间接调用])
  content((0, 2.5), anchor: "north-west", small[
    实测同一句 `write` 写给三个设备分别返回 59、4096 和 59；块设备拒绝 100 字节与偏移 1 的请求，
    字符设备则根本不看偏移。\
    查表分派一千次 18004 拍，换成三个分支逐个判断 16002 拍：每次多两拍，换来上层与设备种类脱钩。])
})
