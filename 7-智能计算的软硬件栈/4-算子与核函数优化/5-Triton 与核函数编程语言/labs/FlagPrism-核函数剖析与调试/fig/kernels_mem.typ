// 实验双核函数 vector_add_kernel 与 rmsnorm_kernel 的分块映射、算术强度与指针可证性对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 左侧：vector_add_kernel
  rect((0, 0.60), (6.90, 6.05), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((3.45, 5.70), anchor: "center", text(fill: accent)[*核函数一 `vector_add_kernel`（一维访存受限）*])

  unit(draw, (0.30, 4.00), (6.60, 5.38),
    tiny[*任务划分与算术强度（$N = 2^(20)$ 单精度）*\ 一维网格 `cdiv(N, 1024) = 1024` 个程序实例\ 读 `x`/`y`、写 `out` 共搬运 12 MiB（12,582,912 B）\ 每元素 1 次加法，算术强度约 $0.083$ FLOP/B],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (0.30, 2.38), (6.60, 3.76),
    tiny[*一维仿射连续指针链*\ `offs = pid * BLOCK + tl.arange(0, BLOCK)`\ 底层 IR 为 `tt.addptr(tt.splat(base), offs)`\ 相邻通道差恒为 4 B，编译期可静态证明连续],
    new: true, w: 0.8pt)

  unit(draw, (0.30, 0.85), (6.60, 2.14),
    tiny[*实测观测表现*\ 单次发射耗时约 0.38 ms；调试器完整输出\ `contiguous`（步长 4 B，跨度 1024 B）],
    bg: white, c: accent, w: 0.75pt)

  // 右侧：rmsnorm_kernel
  let dx = 7.30
  rect((dx, 0.60), (W, 6.05), radius: 0.12, stroke: 0.85pt + warn, fill: warn.lighten(96%))
  content((dx + 3.45, 5.70), anchor: "center", text(fill: warn)[*核函数二 `rmsnorm_kernel`（二维行归约归一化）*])

  unit(draw, (dx + 0.30, 4.00), (dx + 6.60, 5.38),
    tiny[*任务划分与算术强度（$2048 times 1024$ 单精度）*\ 每行 1 个实例（共 2048 个），整行驻留片上\ 含平方、`tl.sum` 块内归约、`tl.sqrt` 与乘权重\ 总流量 24 MiB，算术强度升至约 $0.33$ FLOP/B],
    bg: white, c: warn, w: 0.75pt)

  unit(draw, (dx + 0.30, 2.38), (dx + 6.60, 3.76),
    tiny[*二维运行期行跨步指针链*\ `x_off = row * n_cols + tl.arange(0, BLOCK)`\ 行基址依赖运行期标量乘法 `row * n_cols`\ 超出当前后端一维连续模板的静态可证集合],
    bg: warn.lighten(90%), c: warn, w: 0.8pt)

  unit(draw, (dx + 0.30, 0.85), (dx + 6.60, 2.14),
    tiny[*实测观测表现*\ 重放累加耗时高于向量加；无法静态证明时\ 地址摘要标为 `not captured`，绝不猜测伪造],
    bg: white, c: warn, w: 0.75pt)

  content((W / 2, 0.18), anchor: "center",
    small[对比两个典型核函数，既能看清访存型与归约型算子的负载差异，也能从代码根源理解调试器地址分析的可证性边界])
})
