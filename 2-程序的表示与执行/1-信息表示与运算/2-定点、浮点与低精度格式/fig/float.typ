// 单精度的三段，以及 1/3 的位模式逐段解出来的过程。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let x0 = 1.1
  let bw = 8.0
  content((0, 4.95), anchor: "west",
    small[IEEE 754 binary32 的三段，标准的表 3.5 规定 #sym.space $p = 24$、$e_max = 127$、偏移量也是 127])
  fields(draw, x0, 3.95, bw, 0.42, (
    (1, "S"),
    (8, "阶码 E"),
    (23, "尾数字段 T"),
  ))
  // 1/3 的位模式，三段分别对齐到上面的三个字段
  let seg = (1, 8, 23)
  let labels = ("0", "01111101", "01010101010101010101011")
  let cx = x0
  for (k, w) in seg.enumerate() {
    let fw = bw * w / 32
    rect((cx, 3.3), (cx + fw, 3.68), stroke: 0.8pt + accent, fill: accent.lighten(92%))
    content((cx + fw / 2, 3.49), align(center, mono(labels.at(k))))
    line((cx + fw / 2, 3.68), (cx + fw / 2, 3.95), stroke: (dash: "dotted", paint: accent))
    cx = cx + fw
  }
  content((x0 - 0.15, 3.49), anchor: "east", mono("1/3"))

  // 三段各自解出来是什么。按字段名对照，不画引线，免得线与字相叠
  let notes = (
    [符号位 #sym.space $S$ #sym.space 是 0，所以这个数为正],
    [阶码字段 #sym.space $E$ #sym.space 是 125，减去偏移 127 得到真正的阶 #sym.space $-2$],
    [尾数字段 #sym.space $T$ #sym.space 是 2796203，补上不存的那个首位 1 得到 #sym.space $1.33333334$],
  )
  for (k, body) in notes.enumerate() {
    let y = 2.72 - k * 0.4
    circle((x0 + 0.12, y), radius: 0.055, fill: accent, stroke: none)
    content((x0 + 0.35, y), anchor: "west", small(body))
  }

  // 解码公式与实测
  rect((0, 0.45), (11.0, 1.45), radius: 0.06, stroke: 0.8pt + ink, fill: grey)
  content((0.25, 1.18), anchor: "west",
    small[阶码落在 1 到 254 之间时是规格化数，按 #sym.space $v = (-1)^S times 2^(E - 127) times (1 + T slash 2^23)$ #sym.space 解释])
  content((0.25, 0.75), anchor: "west",
    small[代进去得 #sym.space $2^(-2) times 1.33333334 = 0.333333343$，与硬件算出的 #sym.space `1.0f / 3.0f` #sym.space 逐位相同])
})
