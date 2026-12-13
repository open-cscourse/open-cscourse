// 第 2 步：隔离。蓝色是这一步加进来的地址翻译与特权级，红色是被挡回去的三类访问。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 两个进程
  for (k, (nm, v)) in (("进程甲", "1"), ("进程乙", "2")).enumerate() {
    let y = 3.5 - k * 1.5
    rect((0, y), (3.5, y + 1.25), radius: 0.1, stroke: 1pt + ink, fill: grey)
    content((1.75, y + 1.03), small(nm))
    rect((0.25, y + 0.25), (3.25, y + 0.78), radius: 0.05, stroke: 0.7pt + ink, fill: white)
    content((1.75, y + 0.51), small[`0x404094` 处存着 #v])
  }
  // 页表
  rect((4.4, 2.0), (7.2, 4.75), radius: 0.1, stroke: 1pt + accent, fill: accent.lighten(94%))
  content((5.8, 4.52), small(text(fill: accent)[每个进程一张页表]))
  content((5.8, 3.95), small(text(fill: accent)[虚拟地址在这里被翻译]))
  content((5.8, 3.4), small(text(fill: accent)[成各自的物理地址]))
  content((5.8, 2.75), small(text(fill: accent)[页表只有内核态改得动]))
  content((5.8, 2.25), small(text(fill: accent)[（细节见 4.1.9）]))
  line((3.5, 4.1), (4.4, 3.9), stroke: 0.8pt + accent, mark: arrow(accent))
  line((3.5, 2.6), (4.4, 2.8), stroke: 0.8pt + accent, mark: arrow(accent))

  // 物理内存
  rect((8.1, 2.0), (10.6, 4.75), radius: 0.1, stroke: 1pt + ink, fill: grey)
  content((9.35, 4.5), small[物理内存])
  rect((8.35, 3.6), (10.35, 4.1), radius: 0.05, stroke: 0.7pt + ink, fill: white)
  content((9.35, 3.85), small[甲的那一页])
  rect((8.35, 2.5), (10.35, 3.0), radius: 0.05, stroke: 0.7pt + ink, fill: white)
  content((9.35, 2.75), small[乙的那一页])
  line((7.2, 3.85), (8.35, 3.85), stroke: 0.8pt + accent, mark: arrow(accent))
  line((7.2, 2.75), (8.35, 2.75), stroke: 0.8pt + accent, mark: arrow(accent))

  // 挡回去的三类
  content((11.2, 4.5), anchor: "west", small(text(fill: warn)[三类访问被挡回去]))
  let bad = (
    [写没有映射的地址，收到 11 号信号],
    [执行特权指令 `cli` 也一样],
    [打开 `/dev/mem`，`errno` 是 13],
  )
  for (k, b) in bad.enumerate() {
    let y = 3.6 - k * 0.85
    rect((11.2, y), (14.2, y + 0.72), radius: 0.05, stroke: 0.7pt + warn, fill: warn.lighten(94%))
    content((11.3, y + 0.36), anchor: "west",
      box(width: 2.85cm, par(leading: 0.35em, text(fill: warn, size: 6.2pt, b))))
  }
  content((0, 1.4), anchor: "west",
    small[两个进程是各自独立启动的，程序里那个全局变量的地址在链接时就定死成 `0x404094`，`nm` 查出来也是这个值。])
  content((0, 0.9), anchor: "west",
    small[它们同时在跑，同一个地址上却各看各的值，可见每个进程看到的是属于自己的一整套地址。])
})
