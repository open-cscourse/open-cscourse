// 无丢弃混合专家（Dropless MoE）的前缀和分块对齐重排、持久化分组矩阵乘与加权还原全链路图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.22
  let gap = 0.36
  let W = 4 * bw + 3 * gap  // 13.96 cm

  let stages = (
    (0, [*1. 路由与直方图*],
      [门控选出每词元 Top-K\ 并行统计各专家词元数\ 负载动态偏斜且含空桶], false, ink),
    (1, [*2. 块对齐前缀和*],
      [行数向上补齐为 $B_M$ 倍数\ 求前缀和得偏移与反向表\ 重排词元至连续对齐缓冲], true, accent),
    (2, [*3. 持久化分组乘*],
      [设备端构造虚拟分块表\ 常驻块二分定位所属专家\ 单次启动算完不等长分块], true, warn),
    (3, [*4. 门控加权还原*],
      [每词元按反向表读 $K$ 行\ 乘路由概率在寄存器累加\ 零原子争用还原词元顺序], false, okcol),
  )

  for (idx, title, body, is_hi, col) in stages {
    let x = idx * (bw + gap)
    unit(draw, (x, 2.25), (x + bw, 4.78),
      align(center)[#text(fill: col)[#title] \ #v(4pt) #tiny(body)],
      bg: if col == warn { warn.lighten(92%) } else if col == okcol { okcol.lighten(93%) } else if is_hi { accent.lighten(91%) } else { white },
      c: col, w: 0.85pt)
    if idx < 3 {
      let x_from = x + bw
      let x_to = (idx + 1) * (bw + gap)
      line((x_from + 0.03, 3.51), (x_to - 0.03, 3.51), stroke: 0.85pt + ink, mark: arrow(ink))
    }
  }

  // 下方对比条 静态容量填充 vs 无丢弃块对齐紧凑缓冲
  unit(draw, (0, 0.55), (6.80, 1.92),
    tiny[*朴素静态容量填充（三维批量矩阵乘）*\ 小容量截断会丢弃超载专家词元并损伤模型精度\ 按最热专家统一补齐则冷专家与空专家产生大面积空算],
    bg: warn.lighten(93%), c: warn, w: 0.8pt)

  unit(draw, (7.16, 0.55), (W, 1.92),
    tiny[*无丢弃块对齐紧凑排布（MegaBlocks 路线）*\ 空专家占 0 个分块，非空专家尾部至多补 $B_M - 1$ 行\ 既不丢弃词元、无须主机同步，又满足张量核心对齐],
    bg: accent.lighten(92%), c: accent, w: 0.8pt)

  content((W / 2, 0.14), anchor: "center",
    small[三步核函数链把运行期动态偏斜的多专家路由转化为设备端自包含的紧凑分块流水，兼顾无丢弃精度与硬件吞吐])
})
