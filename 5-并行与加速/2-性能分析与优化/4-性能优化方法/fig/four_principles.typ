// 5.2.4 跨层通用的四大性能优化原则与资源维度改造机制对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 6.68
  let gap = 0.54
  let W = 2 * cw + gap  // 13.90 cm

  // 1. 左上 减少总工作量 W (0 .. 6.68, 3.45 .. 6.45)
  rect((0, 3.45), (cw, 6.45), radius: 0.12, fill: accent.lighten(93%), stroke: 0.85pt + accent)
  content((cw / 2, 6.13), anchor: "center", small(text(fill: accent)[*一、减少总工作量（缩减运算或访问总次数）*]))

  unit(draw, (0.24, 4.58), (2.94, 5.76),
    align(center)[#micro[*朴素全量枚举*\ 复杂度 $O(N^2)$ 重复求值\ 计算未被消费的冗余项]],
    bg: white, c: warn, w: 0.75pt)
  line((3.00, 5.17), (3.68, 5.17), stroke: 0.85pt + accent, mark: arrow(accent))
  content((3.34, 5.46), anchor: "center", micro(text(fill: accent)[降阶\ 剪枝]))
  unit(draw, (3.74, 4.58), (6.44, 5.76),
    align(center)[#micro[*渐近降阶与惰性求值*\ 索引 $O(N log N)$ 代数合并\ 短路提前剪枝与按需算]],
    bg: white, c: okcol, w: 0.80pt)

  content((cw / 2, 3.98), anchor: "center",
    align(center, micro[典型实例包含把逐元素差平方 $3 M N K$ 合并为内积 $2 M N K$，\ 以及过滤链前置高淘汰率低代价谓词与写时复制延迟分配]))

  // 2. 右上 降低单次操作代价 (7.22 .. 13.90, 3.45 .. 6.45)
  let rx = cw + gap
  rect((rx, 3.45), (W, 6.45), radius: 0.12, fill: gold.lighten(93%), stroke: 0.85pt + gold)
  content((rx + cw / 2, 6.13), anchor: "center", small(text(fill: gold)[*二、降低单次操作代价（强度削减与快慢分流）*]))

  unit(draw, (rx + 0.24, 4.58), (rx + 2.94, 5.76),
    align(center)[#micro[*重指令与混合分支*\ 整除取模与通用幂函数\ 主循环夹杂罕见边界项]],
    bg: white, c: warn, w: 0.75pt)
  line((rx + 3.00, 5.17), (rx + 3.68, 5.17), stroke: 0.85pt + gold, mark: arrow(gold))
  content((rx + 3.34, 5.46), anchor: "center", micro(text(fill: gold)[削减\ 分离]))
  unit(draw, (rx + 3.74, 4.58), (rx + 6.44, 5.76),
    align(center)[#micro[*轻量指令与纯净快路径*\ 移位掩码与乘加替代\ 常规热路径剥离慢分支]],
    bg: white, c: okcol, w: 0.80pt)

  content((rx + cw / 2, 3.98), anchor: "center",
    align(center, micro[典型实例包含用 `x * x` 替代 `pow(x, 2)`、步长乘法改指针递增，\ 以及用户态无争用快速锁与矩阵内部完整分块独立向量化]))

  // 3. 左下 空间与预计算换时间 (0 .. 6.68, 0.12 .. 3.12)
  rect((0, 0.12), (cw, 3.12), radius: 0.12, fill: okcol.lighten(93%), stroke: 0.85pt + okcol)
  content((cw / 2, 2.80), anchor: "center", small(text(fill: okcol)[*三、用空间与预计算换时间（记忆化与紧凑布局）*]))

  unit(draw, (0.24, 1.25), (2.94, 2.43),
    align(center)[#micro[*在线重算与散乱指针*\ 热路径重复解同子问题\ 装箱对象膨胀溢出缓存]],
    bg: white, c: warn, w: 0.75pt)
  line((3.00, 1.84), (3.68, 1.84), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((3.34, 2.13), anchor: "center", micro(text(fill: okcol)[缓存\ 紧凑]))
  unit(draw, (3.74, 1.25), (6.44, 2.43),
    align(center)[#micro[*预计算表与紧凑工作集*\ 记忆化查表 $O(1)$ 命中\ 扁平连续数组常驻缓存]],
    bg: white, c: okcol, w: 0.80pt)

  content((cw / 2, 0.65), anchor: "center",
    align(center, micro[典型实例包含推理键值缓存免去前缀重算、预存特征向量范数，\ 以及紧凑连续结构收缩活跃工作集以防片上缓存容量缺失]))

  // 4. 右下 批处理与开销分摊 (7.22 .. 13.90, 0.12 .. 3.12)
  rect((rx, 0.12), (W, 3.12), radius: 0.12, fill: purple.lighten(93%), stroke: 0.85pt + purple)
  content((rx + cw / 2, 2.80), anchor: "center", small(text(fill: purple)[*四、批处理与开销分摊（摊薄固定启动延迟）*]))

  unit(draw, (rx + 0.24, 1.25), (rx + 2.94, 2.43),
    align(center)[#micro[*逐笔零碎调用 ($B = 1$)*\ 每项均付固定开销 $T_0$\ 吞吐远低于半带宽点]],
    bg: white, c: warn, w: 0.75pt)
  line((rx + 3.00, 1.84), (rx + 3.68, 1.84), stroke: 0.85pt + purple, mark: arrow(purple))
  content((rx + 3.34, 2.13), anchor: "center", micro(text(fill: purple)[聚批\ 分摊]))
  unit(draw, (rx + 3.74, 1.25), (rx + 6.44, 2.43),
    align(center)[#micro[*聚合成批 ($B >= 9 B_(1\/2)$)*\ 单项开销降至 $T_0 \/ B$\ 逼近通道或算力峰值]],
    bg: white, c: okcol, w: 0.80pt)

  content((rx + cw / 2, 0.65), anchor: "center",
    align(center, micro[典型实例包含异步输入输出批量提交、日志组提交、核函数融合，\ 以及在尾延迟上限内将单向量乘聚批为高计算强度矩阵乘]))
})
