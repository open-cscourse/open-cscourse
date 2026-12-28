// 7.4.2 二级缓存分组派发重排（左）与瘦长矩阵 Split-K / Stream-K 切分（右）示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽 13.90 cm（含外边距约 14.20 cm，严格小于 14.5 cm）
  rect((0.0, 0.0), (6.72, 6.25), radius: 0.12, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((3.36, 5.90), anchor: "center", text(fill: accent)[*线程块分组派发提升二级缓存命中率*])

  // 左上 朴素行优先派发 4 个块 (0,0)..(0,3)
  rect((0.22, 3.40), (3.22, 5.50), radius: 0.08, fill: white, stroke: 0.7pt + warn)
  content((1.72, 5.24), anchor: "center", tiny(text(fill: warn)[*行优先派发前 4 块*]))
  for r in range(4) {
    for c in range(4) {
      let x0 = 0.62 + c * 0.55
      let y0 = 4.62 - r * 0.28
      let active = (r == 0)
      rect((x0, y0), (x0 + 0.50, y0 + 0.24),
        fill: if active { warn.lighten(72%) } else { grey },
        stroke: 0.45pt + ink)
      if active {
        content((x0 + 0.25, y0 + 0.12), anchor: "center", tiny[#str(c)])
      }
    }
  }
  content((1.72, 3.60), anchor: "center", tiny[读 $1$ 行 $A$ 与 $4$ 列 $B$ 共 $5$ 块])

  // 右上 二维分组派发 4 个块 2x2
  rect((3.48, 3.40), (6.50, 5.50), radius: 0.08, fill: white, stroke: 0.7pt + okc)
  content((4.99, 5.24), anchor: "center", tiny(text(fill: okc)[*二维分组派发前 4 块*]))
  let gmap = ((0, 0, "0"), (1, 0, "1"), (0, 1, "2"), (1, 1, "3"))
  for r in range(4) {
    for c in range(4) {
      let x0 = 3.89 + c * 0.55
      let y0 = 4.62 - r * 0.28
      let active = (r < 2 and c < 2)
      rect((x0, y0), (x0 + 0.50, y0 + 0.24),
        fill: if active { okc.lighten(72%) } else { grey },
        stroke: 0.45pt + ink)
    }
  }
  for (r, c, lbl) in gmap {
    let x0 = 3.89 + c * 0.55
    let y0 = 4.62 - r * 0.28
    content((x0 + 0.25, y0 + 0.12), anchor: "center", tiny[#lbl])
  }
  content((4.99, 3.60), anchor: "center", tiny[读 $2$ 行 $A$ 与 $2$ 列 $B$ 共 $4$ 块])

  unit(draw, (0.22, 0.25), (6.50, 3.10),
    align(center)[#tiny[*二级缓存复用机理*\
      设芯片同时驻留 $16$ 个并发线程块 \
      按 $1 times 16$ 单行派发需拉取 $1 + 16$ 共 $17$ 条输入带 \
      改按 `group_m` 排成 $4 times 4$ 方阵仅需拉取 $8$ 条输入带 \
      无需改动块内算术指令即可使二级缓存复用率翻倍]],
    bg: white, c: accent, w: 0.75pt)

  // 右面板 瘦长矩阵 Split-K 与 Stream-K
  rect((7.08, 0.0), (13.90, 6.25), radius: 0.12, fill: gold.lighten(95%), stroke: 0.8pt + gold)
  content((10.49, 5.90), anchor: "center", text(fill: gold)[*瘦长矩阵归约维切分与流式负载均衡*])

  unit(draw, (7.32, 4.18), (13.66, 5.50),
    align(center)[#tiny[*纯输出维划分（外维小导致核心闲置）*\
      仅按 $(M, N)$ 切出 $3$ 个输出块派发至 $4$ 个核心 \
      第 $4$ 个核心全程闲置，大批次尾波同样产生算力空泡]],
    bg: white, c: warn, w: 0.75pt)

  unit(draw, (7.32, 2.55), (13.66, 3.92),
    align(center)[#tiny[*Split-K 固定归约维切分（提高并发度）*\
      将每个输出块的 $K$ 维均匀切成 $P_K$ 段并行累加 \
      随后通过工作区二次归约或原地原子累加合并结果]],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (7.32, 0.25), (13.66, 2.28),
    align(center)[#tiny[*Stream-K 流式工作单元均摊（消除波次尾块）*\
      将全局 $G_M G_N$ 乘以 $K$ 维总步数展平为统一工作流 \
      按常驻处理器总数均匀切分，如 $12$ 步分给 $4$ 核各跑 $3$ 步 \
      仅在跨输出块交界处执行至多处理器数量级的局部归约]],
    bg: okc.lighten(93%), c: okc, w: 0.8pt)
})
