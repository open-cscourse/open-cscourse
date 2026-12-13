// 第 5 步：伙伴系统。左边是一次分配怎样把高阶的块对半劈开，右边是本机 /proc/buddyinfo
// 的一次快照，由 ../code/m5.c 读出来。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：把一个 4 阶块劈到 1 阶
  let W = 4.4
  let levels = ((4, 1), (3, 2), (2, 4), (1, 8))
  for (i, (ord, cnt)) in levels.enumerate() {
    let y = 2.2 - i * 0.62
    content((-0.15, y + 0.2), anchor: "east", tiny[#{ calc.pow(2, ord) * 4 } KiB])
    for k in range(0, cnt) {
      let w = W / cnt
      let hot = k == 0
      rect((k * w, y), ((k + 1) * w - 0.03, y + 0.4),
        stroke: 0.6pt + (if hot { accent } else { ink }),
        fill: if hot { accent.lighten(80%) } else { grey })
    }
    if i < 3 {
      line((W / calc.pow(2, i) / 2, y), (W / calc.pow(2, i) / 2, y - 0.22),
        stroke: 0.6pt + accent, mark: arrow(accent))
    }
  }
  content((0, -0.35), anchor: "north-west", tiny[要 8 KiB 而手上只有 64 KiB 的块时，对半劈三次。])
  // 右：本机的 buddyinfo 快照
  let cnt = (90871, 101650, 48722, 20919, 15431, 6240, 2444, 991, 462, 280, 34)
  let X0 = 6.4
  let H = 2.6
  let mx = 101650.0
  for (o, c) in cnt.enumerate() {
    let x = X0 + o * 0.42
    let h = H * calc.pow(c / mx, 0.35)
    rect((x, 0), (x + 0.33, h), stroke: 0.6pt + accent, fill: accent.lighten(80%))
    content((x + 0.165, h + 0.06), anchor: "south", text(size: 5pt)[#c])
    content((x + 0.165, -0.08), anchor: "north", text(size: 5pt)[#o])
  }
  content((X0 + 2.3, -0.42), anchor: "north", tiny[阶（第 o 阶的块是 #sym.space.sixth 2#super[o] 个页面）])
  content((X0, H + 0.5), anchor: "south-west", tiny[Normal 域各阶的空闲块数，纵轴压过幂次])
  content((X0, -0.75), anchor: "north-west", tiny[一共 11 阶，最大的块是 2#super[10] 个页面即 4 MiB。])
})
