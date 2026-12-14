// 第 4 步的文件系统这一侧：三层目录叠成一张视图。蓝色是可写的那一层，
// 它一开始是空的；写一个下层来的文件会把整个文件复制上来，删一个下层来的文件
// 只能在这一层盖一个 0,0 的字符设备当白障。各项都由 ../code/overlay.sh 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let layer(y, name, files, new) = {
    unit(draw, (0, y), (1.9, y + 0.62), tiny(name), new: new)
    for (i, f) in files.enumerate() {
      unit(draw, (2.2 + i * 2.0, y), (2.2 + i * 2.0 + 1.8, y + 0.62), tiny(f), new: new,
        bg: if new { accent.lighten(80%) } else { luma(243) })
    }
  }
  layer(3.3, [可写的上层], ([`b.txt` 新内容], [`a.txt` 白障\ 字符设备 0,0]), true)
  layer(2.4, [下层之二], ([`a.txt` 内容“第二层”],), false)
  layer(1.5, [下层之一], ([`a.txt` 内容“第一层”], [`b.txt` 内容“第一层”]), false)
  content((0.95, 1.2), anchor: "north", tiny[只读])
  // 合出来的视图
  unit(draw, (6.6, 1.5), (9.4, 4.0), small[合出来的视图\ \ `a.txt` 已被删除\ `b.txt` 是上层的新内容])
  for y in (3.6, 2.7, 1.8) {
    line((6.1, y), (6.6, 2.75), stroke: 0.7pt + ink, mark: arrow(ink))
  }
  content((8.0, 1.2), anchor: "north", tiny[上层优先，上层没有才往下找])
})
