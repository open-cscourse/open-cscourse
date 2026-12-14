// 第 3 步：梯形分块。把一块连同外面 R 圈拷进局部缓冲区，就地做 R 轮，
// 每轮能算对的范围向内收一圈，R 轮之后正中间那一块正好全对。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：侧视图，梯形
  let y(t) = 1.6 + t * 0.52
  for t in range(5) {
    let half = 2.0 - t * 0.4
    rect((3.0 - half, y(t)), (3.0 + half, y(t) + 0.4), radius: 0.04,
      stroke: 0.6pt + (if t == 4 { warn } else { accent }),
      fill: (if t == 4 { warn.lighten(85%) } else { accent.lighten(88%) }))
    content((3.0, y(t) + 0.2), tiny[第 #t 轮])
  }
  content((3.0, y(5) + 0.1), anchor: "south", small[一块连做 R 轮，能算对的范围每轮向内收一圈])
  line((1.0, 1.45), (5.0, 1.45), stroke: 0.8pt + ink, mark: (start: ">", end: ">",
    fill: ink, scale: 0.5))
  content((3.0, 1.35), anchor: "north", tiny[拷进来的范围：这一块外加 R 圈])
  line((2.2, 1.0), (3.8, 1.0), stroke: 1.2pt + warn, mark: (start: ">", end: ">",
    fill: warn, scale: 0.5))
  content((3.0, 0.9), anchor: "north", tiny(text(fill: warn)[写回去的范围：正中间这一块]))
  // 右：收支
  content((6.0, 3.9), anchor: "north-west", box(width: 8.0cm, small[
    这一块与外面 R 圈共 (T + 2R)² 个格点，装进局部缓冲区之后，R 轮计算全在缓存里做完，
    只在头尾各碰一次内存。访存量因此降到约 1/R，代价是外沿那几圈被重算了。]))
  content((6.0, 2.5), anchor: "north-west", box(width: 8.0cm, small[
    实测 T = 160、R = 16 时多算 19.5% 的格点：一条线程比朴素版慢 18%，
    两条线程却拿到 2.04 倍而朴素版只有 1.56 倍，绝对时间反超 11%；
    四条线程比朴素版的串行快 1.78 倍。分块不是为了让一条线程更快，
    而是把瓶颈从带宽挪回算力。]))
  content((0, 0.55), anchor: "north-west", box(width: 14cm, small[
    这种跨时间步的分块通称梯形分块（trapezoidal blocking）。
    块内的 R 轮是串行的，所以块不能开得太大，否则并行度又掉下去；
    块太小则重算的外沿占比太高。缓存层次本身见 3.3。]))
})
