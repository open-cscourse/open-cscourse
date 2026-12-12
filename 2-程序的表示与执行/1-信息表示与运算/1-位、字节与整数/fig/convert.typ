// 截断与扩展改变位数，有符号与无符号的转换一个位也不动，变的只是读法。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 0.66
  // 画一排字节，hit 为真时整排用蓝色
  let word(x, y, vals, hit: false) = {
    for (k, v) in vals.enumerate() {
      rect((x + k * cw, y), (x + (k + 1) * cw, y + 0.46), radius: 0.05,
        stroke: (if hit { 0.9pt + accent } else { 0.6pt + ink }),
        fill: if hit { accent.lighten(86%) } else { grey })
      content((x + (k + 0.5) * cw, y + 0.23), mono(v))
    }
  }

  content((0, 5.4), anchor: "west", small[位数变了，值就不一定还在])
  content((0, 4.73), anchor: "east", small[])
  word(1.9, 4.5, ("ff", "ff", "ff", "c8"))
  let e = 1.9 + 4 * cw
  content((1.8, 4.73), anchor: "east", small[#mono("int") 的 #sym.minus 56])
  content((e + 0.25, 4.73), anchor: "west", small[截断到八位，只留最低的那个字节])
  line((1.9 + 3.5 * cw, 4.5), (1.9 + 3.5 * cw, 4.1), mark: arrow(accent), stroke: 0.8pt + accent)
  word(1.9 + 3 * cw, 3.6, ("c8",), hit: true)
  let f = 1.9 + 4 * cw
  content((1.9 + 3 * cw - 0.15, 3.83), anchor: "east", small[#mono("int8_t") 的 #sym.minus 56])
  content((f + 0.25, 3.83), anchor: "west", small[同一个字节，再扩回三十二位有两种扩法])

  line((1.9 + 3.2 * cw, 3.6), (1.9 + 3.2 * cw, 3.0), (1.9 + 2 * cw, 3.0),
    (1.9 + 2 * cw, 2.7), mark: arrow(accent), stroke: 0.8pt + accent)
  line((1.9 + 3.8 * cw, 3.6), (1.9 + 3.8 * cw, 3.0), (6.6, 3.0),
    (6.6, 2.7), mark: arrow(accent), stroke: 0.8pt + accent)
  word(1.9, 2.2, ("ff", "ff", "ff", "c8"))
  content((1.9 + 2 * cw, 2.14), anchor: "north", small[符号扩展，仍然是 #sym.minus 56])
  word(6.6 - 2 * cw, 2.2, ("00", "00", "00", "c8"))
  content((6.6, 2.14), anchor: "north", small[零扩展，变成 200])

  // 下半：有符号与无符号比较时发生的隐式转换
  line((0, 1.55), (10.6, 1.55), stroke: (paint: luma(190), dash: "dashed", thickness: 0.5pt))
  content((0, 1.2), anchor: "west",
    small[位数一样时，通常算术转换把有符号的那个转成无符号，位模式一个也不动])
  word(1.9, 0.35, ("ff", "ff", "ff", "ff"), hit: true)
  let p = 1.9 + 4 * cw
  content((1.8, 0.58), anchor: "east", small[#mono("int") 的 #sym.minus 1])
  content((p + 0.3, 0.58), anchor: "west",
    small[同一串位按 #mono("unsigned") 读是 4294967295，所以
      #mono("-1 < 1u") 的结果是假])
})
