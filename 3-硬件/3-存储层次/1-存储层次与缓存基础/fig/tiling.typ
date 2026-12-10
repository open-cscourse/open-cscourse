// 矩阵乘法 C = A × B：朴素算法每次用到 A 的一整行和 B 的一整列，分块算法每次只用 b×b 的小块。
#import "common.typ": *
#show: base
#let mat(ox, oy, name, marks) = {
  import draw: *
  group({
    translate((ox, oy))
    let s = 0.45
    for i in range(8) { for j in range(8) {
      rect((j * s, -i * s), ((j + 1) * s, -(i + 1) * s), stroke: 0.3pt + luma(190), fill: white)
    } }
    for (r0, r1, c0, c1) in marks {
      rect((c0 * s, -r0 * s), (c1 * s, -r1 * s), stroke: 0.8pt + accent, fill: accent.lighten(55%))
    }
    rect((0, 0), (8 * s, -8 * s), stroke: 1pt + ink)
    content((4 * s, 0.15), text(weight: "bold", name), anchor: "south")
  })
}
#canvas(length: 0.75cm, {
  import draw: *
  let op(x, y, t) = content((x, y), text(size: 10pt, t))
  // 朴素：C 的一个元素用到 A 的一行和 B 的一列
  mat(0, 0, [C], ((2, 3, 5, 6),)); op(4.2, -1.8, [＝])
  mat(4.8, 0, [A], ((2, 3, 0, 8),)); op(9.0, -1.8, [×])
  mat(9.6, 0, [B], ((0, 8, 5, 6),))
  content((7.0, -4.3), text(fill: accent)[朴素算法：算 C 的一个元素\ 要读 A 的一整行和 B 的一整列])
  // 分块：C 的一个 4×4 块用到 A 和 B 的各一个块（在 kk 方向上累加）
  mat(0, -5.8, [C], ((0, 4, 4, 8),)); op(4.2, -7.6, [＝])
  mat(4.8, -5.8, [A], ((0, 4, 0, 4),)); op(9.0, -7.6, [×])
  mat(9.6, -5.8, [B], ((0, 4, 4, 8),))
  content((7.0, -10.1), text(fill: accent)[分块算法：每次只在三个 4×4 的小块之间\ 做乘加，小块可以一直留在缓存里])
})
