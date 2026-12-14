// 其余三类案例的依赖结构：动态规划的波前、图上的前沿推进、随机梯度下降的稀疏更新。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 一、动态规划的波前
  content((1.85, 4.15), anchor: "south", small[动态规划：按反对角线推进])
  for i in range(5) {
    for j in range(5) {
      let d = i + j
      rect((0.6 + j * 0.46, 3.6 - i * 0.46), (0.6 + j * 0.46 + 0.4, 3.6 - i * 0.46 + 0.4),
        radius: 0.03, stroke: 0.4pt + (if d == 4 { accent } else { ink }),
        fill: if d == 4 { accent.lighten(78%) } else if d < 4 { grey } else { white })
    }
  }
  content((1.85, 1.45), anchor: "north", box(width: 4.2cm, align(center, tiny[
    蓝色这一条上的格子只读左上方已经算好的值，互不依赖；$n + m - 1$ 条对角线依次推进])))
  // 二、图的前沿推进
  content((7.0, 4.15), anchor: "south", small[图计算：按前沿一层层推进])
  for (k, n) in ((1,), (3,), (5,), (2,)).enumerate() {
    let cnt = n.at(0)
    for q in range(cnt) {
      circle((5.4 + k * 1.05, 2.65 + (calc.div-euclid(cnt - 1, 1) / 2 - q) * 0.46),
        radius: 0.15, stroke: 0.5pt + (if k == 2 { accent } else { ink }),
        fill: if k == 2 { accent.lighten(78%) } else { grey })
    }
  }
  content((7.0, 1.45), anchor: "north", box(width: 4.4cm, align(center, tiny[
    一层之内各顶点并行展开，层与层之间要同步；各顶点的度数相差几个数量级，
    所以要靠窃取来均衡，见 5.1.7])))
  // 三、随机梯度下降的稀疏更新
  content((11.9, 4.15), anchor: "south", small[机器学习：互不相交的稀疏更新])
  for k in range(12) {
    let hit = (1, 4, 9).contains(k)
    let hit2 = (2, 7).contains(k)
    rect((9.8 + k * 0.37, 3.2), (9.8 + k * 0.37 + 0.31, 3.6), radius: 0.03,
      stroke: 0.4pt + (if hit { accent } else if hit2 { warn } else { ink }),
      fill: if hit { accent.lighten(78%) } else if hit2 { warn.lighten(80%) } else { grey })
  }
  content((9.7, 3.4), anchor: "east", tiny[参数])
  content((9.8, 2.95), anchor: "north-west", tiny(text(fill: accent)[线程 1 这一步要改的三个分量]))
  content((9.8, 2.55), anchor: "north-west", tiny(text(fill: warn)[线程 2 这一步要改的两个分量]))
  content((11.9, 1.45), anchor: "north", box(width: 4.4cm, align(center, tiny[
    每一步只改参数向量里的少数几个分量，两条线程撞上同一个分量的概率很低，
    偶尔丢一次更新也只相当于一点噪声])))
  content((0, 0.35), anchor: "north-west", box(width: 14cm, small[
    这三类案例各自的依赖结构。它们的共同点是依赖并不密集：动态规划的依赖只指向左上方，
    图的依赖只跨越一层，随机梯度下降的依赖只在两条线程恰好撞上同一个分量时才出现。]))
})
