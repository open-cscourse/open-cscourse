// 7.3.5 显式片上专用存储域分配与异步 DMA 同步屏障注入
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.0, 2.0), (3.6, 3.9),
    [片外高带宽显存\ #small[全局地址空间 HBM]],
    tone: "grey")

  card(draw, (4.5, 2.0), (8.5, 3.9),
    [硬件异步搬运引擎\ #small[`cp.async` / TMA / MTE]],
    tone: "blue")

  card(draw, (9.4, 2.0), (13.2, 3.9),
    [片上专用高速缓存\ #small[共享内存或 L0A / L0B]],
    tone: "blue")

  card(draw, (14.1, 2.0), (17.2, 3.9),
    [矩阵单元与累加器\ #small[寄存器片段或 L0C]],
    tone: "green")

  line((3.6, 2.95), (4.5, 2.95), stroke: 0.9pt + c_blue, mark: arrow(c_blue))
  line((8.5, 2.95), (9.4, 2.95), stroke: 0.9pt + c_blue, mark: arrow(c_blue))
  line((13.2, 2.95), (14.1, 2.95), stroke: 0.9pt + c_green, mark: arrow(c_green))

  // 底部自动注入的依赖屏障
  card(draw, (1.4, -0.15), (16.8, 1.35),
    [读写依赖分析自动注入同步屏障（`wait_group`、`bar.sync` 或 `wait_flag`）\
     #small[阻断矩阵单元提前读取未完数据，防止下一轮异步搬运覆盖在用分块]],
    tone: "orange")

  line((11.3, 1.35), (13.65, 2.85), stroke: (paint: c_orange, thickness: 0.9pt, dash: "dashed"), mark: arrow(c_orange))
})
