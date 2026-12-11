// 地址空间限定符把分块大小与便笺容量绑在一起：装得下就编译通过，装不下编译器当场报错。
// 条的长度按字节数画，数据取自 ../code/p3.c 与 ../code/p2.c 的编译结果。
#import "common.typ": *
#show: base
#let u = 0.0000686
#canvas(length: 1cm, {
  import draw: *
  let row(y, name, cap, used, label, over) = {
    content((1.95, y + 0.23), anchor: "east", text(size: 6pt, name))
    rect((2.0, y), (2.0 + cap * u, y + 0.46), fill: white, stroke: 0.7pt + ink)
    rect((2.0, y), (2.0 + calc.min(used, cap) * u, y + 0.46),
      fill: if over { warn.lighten(60%) } else { accent.lighten(70%) }, stroke: none)
    if over {
      rect((2.0 + cap * u, y), (2.0 + used * u, y + 0.46), fill: warn.lighten(80%),
        stroke: (paint: warn, dash: "dashed", thickness: 0.5pt))
    }
    rect((2.0, y), (2.0 + cap * u, y + 0.46), fill: none, stroke: 0.7pt + ink)
    content((2.0 + calc.max(used, cap) * u + 0.12, y + 0.23), anchor: "west", text(size: 6pt, label))
  }
  content((2.0, 3.6), anchor: "west", small[分块边长取 14：三块便笺都装得下，编译通过])
  row(3.0, [`__nram__ nin[2][IBLK]`], 65536, 65536, [两份输入块 65536 字节，正好填满 64 KiB], false)
  row(2.4, [`__wram__ nwt[2][WBLK]`], 65536, 36864, [两份权重块 36864 字节], false)
  row(1.8, [`__oram__ nout[2][OBLK]`], 32768, 25088, [两份输出块 25088 字节], false)
  content((2.0, 1.2), anchor: "west", small[
    分块边长改成 28：一条矩阵指令能流 784 个位置，可是便笺装不下])
  row(0.6, [`__nram__ nin[IBLK]`], 65536, 115200, text(fill: warn)[一份输入块就要 115200 字节], true)
  row(0.0, [`__oram__ nout[OBLK]`], 32768, 50176, text(fill: warn)[一份输出块就要 50176 字节], true)
  content((2.0, -0.6), anchor: "west", text(size: 6pt, fill: warn)[
    `error: static assertion failed: "input tile does not fit in NRAM"`])
})
