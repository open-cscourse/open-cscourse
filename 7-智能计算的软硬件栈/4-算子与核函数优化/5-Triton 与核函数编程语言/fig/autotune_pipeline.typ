// 自动调优的硬件资源约束权衡与核函数四级分层调试阶梯示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 左侧：自动调优空间与资源墙
  rect((0, 0.60), (6.90, 5.85), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((3.45, 5.50), anchor: "center", text(fill: accent)[*自动调优参数空间与片上资源约束*])

  unit(draw, (0.30, 3.85), (6.60, 5.20),
    tiny[*三组核心可调超参数*\ 分块尺寸 `BM, BN, BK`（决定复用率与网格块数）\ 线程束数 `num_warps`（决定块内并行度与寄存器压力）\ 流水级数 `num_stages`（决定预取缓冲深度与延迟隐藏）],
    new: true, w: 0.8pt)

  unit(draw, (0.30, 2.15), (6.60, 3.58),
    tiny[*片上资源硬边界（以 96 KiB 共享内存上限为例）*\ 缓冲需求 $= S times (B_M B_K + B_K B_N) times "字节数"$\ `128x128x32` 三级流水占 `48 KiB`（合法且高复用）\ `256x256x64` 四级流水需 `256 KiB`（超限直接淘汰）],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (0.30, 0.88), (6.60, 1.88),
    tiny[*跨平台移植准则*\ 先按目标芯片片上容量过滤合法块，再实测计时择优],
    bg: white, c: ink, w: 0.75pt)

  // 右侧：四级分层调试阶梯
  let dx = 7.30
  rect((dx, 0.60), (W, 5.85), radius: 0.12, stroke: 0.85pt + warn, fill: warn.lighten(96%))
  content((dx + 3.45, 5.50), anchor: "center", text(fill: warn)[*由浅入深的四级核函数排错阶梯*])

  let steps = (
    (4.30, 5.20, [*第一级（编译期静态断言）*\ 拦截非二次幂非法块尺寸与维度不匹配]),
    (3.16, 4.06, [*第二级（主机解释模拟模式）*\ 在主机单步核查指针偏移与尾块边界掩码]),
    (2.02, 2.92, [*第三级（设备断言与语句级观测）*\ 先由摘要锁定首现异常语句，再转储通道值]),
    (0.88, 1.78, [*第四级（端到端与反向梯度核验）*\ 覆盖非整除边角形状与有限差分梯度检验]),
  )
  for (idx, (y0, y1, body)) in steps.enumerate() {
    unit(draw, (dx + 0.30, y0), (dx + 6.60, y1), tiny(body),
      bg: if idx == 2 { warn.lighten(90%) } else { white },
      c: warn, w: 0.75pt)
    if idx < 3 {
      let next_y1 = steps.at(idx + 1).at(1)
      line((dx + 3.45, y0), (dx + 3.45, next_y1), stroke: 0.75pt + warn, mark: arrow(warn))
    }
  }

  content((W / 2, 0.18), anchor: "center",
    small[自动调优解决“合法实现里哪组参数最快”，分层排错阶梯解决“并发核函数出错时怎样以最小代价定位根因”])
})
