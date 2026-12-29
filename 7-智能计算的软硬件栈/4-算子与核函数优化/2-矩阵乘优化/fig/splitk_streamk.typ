// 图 5：瘦长矩阵归约维切分（Split-K）与流式工作单元均摊（Stream-K）对比。
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 第 1 行：纯输出维划分（尾波闲置）
  card(draw, (0.0, 5.10), (4.60, 6.95),
    [*纯输出维划分*\
     $3$ 个输出块派给 $4$ 核],
    bg: red_f, stroke_c: red_s)

  for idx in range(3) {
    let x0 = 5.10 + idx * 3.10
    card(draw, (x0, 5.10), (x0 + 2.85, 6.95),
      small[核心 #str(idx)\ 独占输出块 #str(idx)],
      bg: blue_f, stroke_c: blue_s)
  }
  card(draw, (14.40, 5.10), (17.35, 6.95),
    small[核心 $3$\ 全程闲置],
    bg: gray_f, stroke_c: red_s)

  // 第 2 行：Split-K 固定切分
  card(draw, (0.0, 2.55), (4.60, 4.40),
    [*Split-K 切分*\
     每块 $K$ 维均匀切 $P_K$ 段],
    bg: orange_f, stroke_c: orange_s)

  card(draw, (5.10, 2.55), (12.60, 4.40),
    [$3 times P_K$ 个分段线程块并发累加部分和\
     填满瘦长矩阵空闲核心，但非整除尾波仍在],
    bg: white, stroke_c: orange_s)

  card(draw, (13.05, 2.55), (17.35, 4.40),
    small[全部输出块\ 均需跨段归约],
    bg: orange_f, stroke_c: orange_s)

  // 第 3 行：Stream-K 流式均摊
  card(draw, (0.0, 0.0), (4.60, 1.85),
    [*Stream-K 均摊*\
     $12$ 个基本步均分 $4$ 核],
    bg: green_f, stroke_c: green_s)

  let sk = (
    (5.10, [核心 $0$（$3$ 步）\ 块 $0$ 前 $3$ 步]),
    (8.20, [核心 $1$（$3$ 步）\ 块 $0$ 尾 + 块 $1$ 头]),
    (11.30, [核心 $2$（$3$ 步）\ 块 $1$ 尾 + 块 $2$ 头]),
    (14.40, [核心 $3$（$3$ 步）\ 块 $2$ 后 $3$ 步]),
  )
  for (x0, txt) in sk {
    card(draw, (x0, 0.0), (x0 + 2.85, 1.85), small(txt), bg: green_f, stroke_c: green_s)
  }
})
