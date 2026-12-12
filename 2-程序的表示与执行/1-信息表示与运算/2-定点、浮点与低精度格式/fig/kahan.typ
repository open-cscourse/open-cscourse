// 一次加法丢掉了什么，补偿求和怎样把它捡回来，以及四种次序的实测误差。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let x0 = 1.9
  let u = 0.185          // 一位尾数的宽度
  content((0, 4.75), anchor: "west",
    small[部分和已经很大时，新项对阶右移，落到 24 位尾数之外的部分在这一次加法里被舍掉])
  // 部分和 s 的 24 位尾数
  rect((x0, 4.0), (x0 + 24 * u, 4.35), stroke: 0.8pt + ink, fill: grey)
  content((x0 + 12 * u, 4.175), align(center, small[部分和 #sym.space $s$ #sym.space 的 24 位尾数]))
  content((x0 - 0.15, 4.175), anchor: "east", mono("s"))
  // 新项 y 对阶后右移 17 位
  rect((x0 + 17 * u, 3.5), (x0 + 41 * u, 3.85), stroke: 0.8pt + accent, fill: accent.lighten(90%))
  content((x0 + 41 * u + 0.25, 3.675), anchor: "west", small[新项 #sym.space $y$ #sym.space 的尾数，已经对阶右移])
  content((x0 - 0.15, 3.675), anchor: "east", mono("y"))
  // 对齐到部分和以后，右边这一截装不下
  line((x0 + 24 * u, 3.4), (x0 + 24 * u, 4.45), stroke: (dash: "dashed", paint: warn))
  rect((x0 + 24 * u, 2.9), (x0 + 41 * u, 3.25), stroke: 0.8pt + warn, fill: warn.lighten(90%))
  content((x0 + 32.5 * u, 3.075), align(center, small[这一截装不下，被舍掉]))
  line((x0 + 24.5 * u, 3.5), (x0 + 24.5 * u, 3.3), mark: arrow(warn), stroke: 0.6pt + warn)
  content((x0 + 41 * u + 0.25, 3.075), anchor: "west",
    small(text(fill: warn)[补偿求和把它存进 #sym.space `c`，下次先还回去]))

  // 四种次序的实测相对误差，条的长度按误差的对数画
  content((0, 2.3), anchor: "west",
    small[累加 #sym.space $1 slash 1$ 到 #sym.space $1 slash 10^7$，参考值 16.695311，条的长度按相对误差的对数画])
  let rows = (
    ("从前往后", "15.403683", "7.7e-02", 7.736e-2),
    ("从后往前", "16.686031", "5.6e-04", 5.559e-4),
    ("每 1024 项一块", "16.695343", "1.9e-06", 1.892e-6),
    ("Kahan 补偿", "16.695311", "5.0e-08", 5.024e-8),
  )
  for (k, (name, v, e, val)) in rows.enumerate() {
    let y = 1.75 - k * 0.42
    content((1.85, y + 0.19), anchor: "east", small(name))
    content((2.05, y + 0.19), anchor: "west", mono(v))
    // 相对误差从 1e-8 到 1e-1，横跨七个数量级
    let w = 5.6 * (calc.log(val) + 8) / 7
    rect((3.9, y + 0.04), (3.9 + w, y + 0.34), radius: 0.04,
      stroke: 0.6pt + (if k == 3 { accent } else { warn }),
      fill: if k == 3 { accent.lighten(85%) } else { warn.lighten(88%) })
    content((3.9 + w + 0.12, y + 0.19), anchor: "west", small[相对误差 #e])
  }
  content((0, 0.0), anchor: "west",
    small[最后一行已经到了单精度本身的分辨极限 #sym.space $2^(-24) approx 6 times 10^(-8)$，再补也没有余地])
})
