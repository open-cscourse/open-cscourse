// 不搬数据的代价。左边是两种遍历在缓冲区上留下的足迹，右边是同一个按元素加法在三种
// 情形下的耗时，数字由 ../code/t2.c 在一台 x86-64 机器上测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let w = 0.34
  // 左：缓冲区按行主序排成 6×6，两条遍历路线
  content((0, 2.5), anchor: "west", small[缓冲区（行主序）])
  for i in range(6) {
    for j in range(6) {
      cell(draw, j * w, 2.2 - (i + 1) * w, w, w, "", white)
    }
  }
  for i in range(6) {   // 缓存行的边界：一行一条
    line((0, 2.2 - i * w), (6 * w, 2.2 - i * w), stroke: 0.5pt + luma(190))
  }
  line((w / 2, 2.2 - w / 2), (5.5 * w, 2.2 - w / 2), stroke: 1pt + accent, mark: arrow(accent))
  line((w / 2, 2.2 - w / 2), (w / 2, 2.2 - 5.5 * w), stroke: 1pt + warn, mark: arrow(warn))
  content((0, 0.0), anchor: "north-west", tiny[
    #text(fill: accent)[连续视图里相邻两次访问相差 1 个元素]\
    #text(fill: warn)[转置视图里相邻两次相差 n 个元素，每次换一条缓存行]])

  // 右：三种情形的耗时
  let x0 = 3.9
  let scale = 0.035
  let bar(y, len, col, name, note) = {
    rect((x0, y), (x0 + len * scale, y + 0.3), stroke: none, fill: col)
    content((x0 - 0.1, y + 0.15), anchor: "east", tiny[#name])
    content((x0 + len * scale + 0.1, y + 0.15), anchor: "west", tiny[#note])
  }
  content((x0 - 0.1, 2.5), anchor: "west", small[2048×2048 的按元素加法，每遍的毫秒数])
  bar(1.85, 150, warn.lighten(30%), [转置视图], [150 ms])
  bar(1.35, 36, accent.lighten(30%), [连续视图], [36 ms，差 4 倍])
  bar(0.85, 4.3, accent, [连续且走快路径], [4.3 ms，再差 8 倍])
  bar(0.25, 85, luma(170), [紧凑化一次], [85 ms，不到一遍就赚回来])
})
