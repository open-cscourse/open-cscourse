// 第 3 步：要到的不等于用上的。四根横条是同一片 256 MiB 匿名映射在四个时刻的占用，
// 数字由 ../code/m3.c 的 touch 模式测得。
#import "common.typ": *
#show: base
#let W = 6.6
#let rows = (("刚 mmap 回来", 262144, 0, "缺页 0 次"),
  ("每 2 MiB 碰一个字节（关掉大页）", 262144, 512, "缺页 128 次"),
  ("每一页都碰一个字节（关掉大页）", 262144, 262144, "再缺页 65408 次"),
  ("每 2 MiB 碰一个字节（开着大页）", 262144, 262144, "缺页 128 次"))
#canvas(length: 1cm, {
  import draw: *
  for (i, (name, vsz, rss, note)) in rows.enumerate() {
    let y = -i * 0.72
    content((-0.15, y + 0.22), anchor: "east", small[#name])
    rect((0, y), (W, y + 0.44), stroke: 0.7pt + ink, fill: white)
    rect((0, y), (W * rss / vsz, y + 0.44), stroke: 0.7pt + accent, fill: accent.lighten(78%))
    content((W + 0.15, y + 0.22), anchor: "west",
      tiny[常驻 #{calc.round(rss / 1024)} MiB，#note])
  }
  content((0, 0.55), anchor: "south-west", tiny[空框是占掉的 256 MiB 地址空间，实心是真占着的物理内存])
  content((-5.0, -3.0), anchor: "north-west", small[映射本身只记一笔账，碰过的页才有物理内存。])
})
