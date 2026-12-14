// 第 1 步：数据并行算的是同一个和，只是加的次序不同。八个样本的梯度按三种次序相加，
// 蓝色是数据并行实际走的那一条。相对差别取自 ../code/d1.c 在四个进程下的实测。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 0.62
  let row(y, lab, col) = {
    content((-0.15, y + 0.18), anchor: "east", tiny[#lab])
    for i in range(8) {
      unit(draw, (i * cw, y), (i * cw + cw - 0.06, y + 0.36), tiny[$g_#i$],
        col: col, bg: col.lighten(90%))
    }
  }
  // 其一：单进程把整批一次算完，批维度上的累加是一条龙
  row(2.6, [单进程整批], ink)
  for i in range(7) {
    line((i * cw + cw - 0.06, 2.78), ((i + 1) * cw, 2.78), mark: arrow(ink), stroke: 0.7pt + ink)
  }
  content((8 * cw + 0.1, 2.78), anchor: "west", tiny[逐个累加])
  // 其二：两个进程各算各的一块，再按进程号相加
  row(1.5, [两进程按次序归约], accent)
  for g in range(2) {
    line((g * 4 * cw + 0.1, 1.42), (g * 4 * cw + 4 * cw - 0.16, 1.42), stroke: 1pt + accent)
    line((g * 4 * cw + 2 * cw - 0.03, 1.42), (g * 4 * cw + 2 * cw - 0.03, 1.12),
      mark: arrow(accent), stroke: 1pt + accent)
    unit(draw, (g * 4 * cw + 1.2 * cw, 0.72), (g * 4 * cw + 2.8 * cw, 1.12),
      tiny[块和 #g], new: true)
  }
  line((2 * cw, 0.92), (4 * cw + 1.2 * cw, 0.92), mark: arrow(accent), stroke: 1pt + accent)
  content((8 * cw + 0.1, 0.92), anchor: "west", tiny[两块的和再相加一次])
  // 其三：调库的全归约，求和次序由库里的算法决定
  row(-0.3, [调库全归约], warn)
  for g in range(4) {
    line((g * 2 * cw + 0.1, -0.38), (g * 2 * cw + 2 * cw - 0.16, -0.38), stroke: 0.8pt + warn)
  }
  for g in range(2) {
    line((g * 4 * cw + cw, -0.62), (g * 4 * cw + 3 * cw, -0.62), stroke: 0.8pt + warn)
  }
  line((2 * cw, -0.86), (6 * cw, -0.86), stroke: 0.8pt + warn)
  content((8 * cw + 0.1, -0.5), anchor: "west", tiny[两两配对，次序由算法定])
  content((-1.9, -1.2), anchor: "north-west", note(13.2cm)[三条路算的都是同一个和 $sum_s g_s$，差别只在加法的结合次序。按进程号从小到大归约（蓝）与单进程逐块算出来再按块号相加的结果逐位相同，2、4、8 个进程下都是 0 个元素有差别；调库的全归约（红）在四个进程下有 6.7% 的元素落在最低一两位上，最大相对差 $1.8 times 10^(-16)$；单进程整批一次算完（灰）的最大相对差是 $5.4 times 10^(-16)$。])
})
