// 第 2 步：压缩行存储，以及一个非零元的收支。数字由 ../code/s2.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：稀疏矩阵本身
  let nz = ((0, 1), (0, 3), (1, 0), (1, 2), (2, 2), (3, 1), (3, 3))
  for i in range(4) {
    for j in range(4) {
      let on = nz.contains((i, j))
      rect((0.6 + j * 0.42, 3.4 - i * 0.42), (0.6 + j * 0.42 + 0.36, 3.4 - i * 0.42 + 0.36),
        radius: 0.03, stroke: 0.4pt + (if on { accent } else { luma(190) }),
        fill: if on { accent.lighten(78%) } else { white })
    }
  }
  content((1.44, 3.92), anchor: "south", small[稀疏矩阵])
  // 右：三个数组
  let arr(y, lab, vals, col) = {
    content((3.4, y + 0.17), anchor: "east", tiny(lab))
    for (k, v) in vals.enumerate() {
      rect((3.5 + k * 0.56, y), (3.5 + k * 0.56 + 0.52, y + 0.34), radius: 0.03,
        stroke: 0.4pt + col, fill: col.lighten(88%))
      content((3.5 + k * 0.56 + 0.26, y + 0.17), tiny[#v])
    }
  }
  arr(3.4, [值], (3, 7, 2, 9, 4, 8, 1), accent)
  arr(2.8, [列下标], (1, 3, 0, 2, 2, 1, 3), accent)
  arr(2.2, [行起点], (0, 2, 4, 5, 7), ink)
  content((7.9, 3.57), anchor: "west", tiny[每个非零元 4 字节])
  content((7.9, 2.97), anchor: "west", tiny[每个非零元 4 字节])
  content((7.1, 2.37), anchor: "west", tiny[每行一项，摊到非零元上可以忽略])
  // 收支
  rect((0.6, 0.95), (6.4, 1.85), radius: 0.08, stroke: 1pt + warn, fill: warn.lighten(94%))
  content((3.5, 1.4), align(center, tiny[
    一个非零元：读 8 字节、对向量做一次聚集，做 2 次浮点运算 \
    算术强度 $2 slash 8 = 0.25$ 次浮点运算每字节]))
  content((6.8, 1.4), anchor: "west", box(width: 6.8cm, tiny[
    本机两条线程顺序读到 21.1 GB/s，按这个强度算，整台机器上这个算子的上限是
    5.3 GFLOP/s。实测最快的一档 3.65 GFLOP/s，用掉了上限的 69%。
    聚集的访存代价取决于列下标的局部性，见 5.1.8。]))
  content((0, 0.7), anchor: "north-west", box(width: 14cm, small[
    压缩行存储把非零元按行连续排好，另用一个数组记下每行从哪里开始。
    这种格式省下了全部零元的空间，但也把算术强度压到了很低的位置：
    稠密矩阵乘每读一个元素能做几十次乘加，这里只能做一次。]))
})
