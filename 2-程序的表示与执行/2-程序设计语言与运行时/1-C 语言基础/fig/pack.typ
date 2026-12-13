// 第 0 步：一个不超过四个字节的单词打进一个 32 位整数，表是定长数组，查找是线性的。
// 各个数由 ../code/w0.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 0.95
  content((0, 3.9), anchor: "west", small[单词 #mono("the") 的三个字节])
  cells(draw, 0, 3.05, cw, 0.5, ("'t' 74", "'h' 68", "'e' 65"))
  for k in range(3) {
    line((0.47 + k * cw, 3.05), (1.2 + 0.47 + (3 - k) * cw, 2.1),
      stroke: 0.6pt + accent, mark: arrow(accent))
  }
  content((3.2, 3.3), anchor: "west", small(text(fill: accent)[第 #mono("i") 个字节左移 #mono("8*i") 位]))
  cells(draw, 1.2, 1.6, cw, 0.5, ("00", "65", "68", "74"), hit: (1, 2, 3))
  content((1.2, 1.45), anchor: "north-west",
    small[一个 #mono("uint32_t") 的键，值是 #mono("0x00656874")])
  content((0, 0.55), anchor: "west",
    small(text(fill: warn)[四个字节是硬上限，实测 20 万个单词里有 70679 个装不下，只能放弃]))

  // 定长数组与线性查找
  let tx = 7.4
  content((tx, 3.9), anchor: "west", small[#mono("key[5]") 与 #mono("count[5]")])
  for k in range(5) {
    let y = 3.25 - k * 0.52
    rect((tx, y), (tx + 1.6, y + 0.46), stroke: 0.6pt + ink, fill: grey)
    rect((tx + 1.6, y), (tx + 2.6, y + 0.46), stroke: 0.6pt + ink, fill: white)
    content((tx + 0.8, y + 0.23), mono(("00656874", "0000666f", "00646e61",
      "00006f74", "74616874").at(k)))
    content((tx + 2.1, y + 0.23), mono(("29723", "17604", "17573", "17506", "11568").at(k)))
  }
  line((5.3, 1.85), (tx - 0.35, 1.85), (tx - 0.35, 3.48), (tx - 0.1, 3.48),
    stroke: 0.7pt + ink, mark: arrow(ink))
  line((tx - 0.35, 3.25), (tx - 0.35, 0.85), stroke: 0.6pt + ink, mark: arrow(ink))
  content((tx - 0.5, 2.6), anchor: "east", small[线性查找：从头比到尾])
})
