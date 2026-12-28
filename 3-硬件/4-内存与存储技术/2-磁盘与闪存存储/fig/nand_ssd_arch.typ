// 3.4.2 NAND 闪存多电平页块约束与 NVMe 固态硬盘三级并行架构图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏外框 (0 .. 6.95)
  rect((0, 0), (6.95, 6.30), radius: 0.12, fill: grey.lighten(60%), stroke: 0.8pt + ink)
  content((3.47, 5.96), anchor: "center", [*NAND 闪存多电平电压窗与页块粒度约束*])

  // 左上 SLC vs TLC 阈值电压窗口示意
  rect((0.24, 3.32), (6.72, 5.60), radius: 0.08, fill: white, stroke: 0.7pt + ink)
  content((3.48, 5.36), anchor: "center", tiny[*电荷陷阱单元阈值电压 $V_"th"$ 分布窗口收窄 (SLC 对比 TLC)*])

  // SLC 2 态
  content((0.72, 4.82), anchor: "center", tiny[*SLC*])
  line((1.15, 4.62), (6.45, 4.62), stroke: 0.7pt + ink)
  unit(draw, (1.45, 4.66), (3.15, 5.06), tiny[擦除态 `1`], bg: okcol.lighten(88%), c: okcol, w: 0.65pt)
  unit(draw, (4.35, 4.66), (6.05, 5.06), tiny[编程态 `0`], new: true, w: 0.65pt)
  line((3.75, 4.55), (3.75, 5.12), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"))

  // TLC 8 态
  content((0.72, 3.92), anchor: "center", tiny[*TLC*])
  line((1.15, 3.65), (6.45, 3.65), stroke: 0.7pt + ink)
  let tlc_lbls = ("111", "110", "100", "000", "010", "011", "001", "101")
  for k in range(8) {
    let lx = 1.25 + k * 0.64
    unit(draw, (lx, 3.69), (lx + 0.54, 4.22), tiny[#tlc_lbls.at(k)],
      bg: if k == 0 { okcol.lighten(88%) } else { accent.lighten(88%) },
      c: if k == 0 { okcol } else { accent }, w: 0.55pt)
  }
  content((3.48, 3.47), anchor: "center", tiny[单单元存 `3` 比特需区分 `8` 态，电压保护窗收窄且寿命缩短])

  // 左下 闪存块与页的不对称粒度
  rect((0.24, 0.22), (6.72, 3.08), radius: 0.08, fill: white, stroke: 0.75pt + warn)
  content((3.48, 2.82), anchor: "center", small(text(fill: warn)[*闪存块 (Block，数 MiB) 整块擦除粒度 (`~3 ms`)*]))

  for p in range(3) {
    let py = 1.98 - p * 0.52
    unit(draw, (0.48, py), (4.82, py + 0.42),
      tiny[闪存页 Page #p 数据区 (`4` 至 `16 KiB`)], new: true, w: 0.65pt)
    unit(draw, (4.90, py), (6.48, py + 0.42),
      tiny[带外区 `OOB`], bg: grey, w: 0.65pt)
  }
  content((3.48, 0.55), anchor: "center",
    tiny[*核心铁律* 读 (`~40 us`) 与编程 (`~400 us`) 按页执行 \ 擦除前严禁原地覆写，更新必须异地写入新空闲页])

  // 右栏外框 (7.25 .. 14.20)
  rect((7.25, 0), (14.20, 6.30), radius: 0.12, fill: grey.lighten(60%), stroke: 0.8pt + ink)
  content((10.72, 5.96), anchor: "center", [*现代 NVMe 固态硬盘三级并行硬件架构*])

  // 主机接口
  unit(draw, (7.50, 5.05), (13.95, 5.62),
    tiny[*主机高速接口 (`PCIe 4.0/5.0` 与 `NVMe` 多对并行队列)*],
    bg: ink.lighten(90%), w: 0.8pt)

  line((9.50, 5.05), (9.50, 4.72), stroke: 0.85pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.6))

  // SSD 控制器与板载 DRAM
  unit(draw, (7.50, 3.16), (11.45, 4.70),
    tiny[*SSD 多核控制器芯片* \
      `NVMe` 队列仲裁与 `DMA` 引擎 \
      闪存转换层 (`FTL`) 固件核心 \
      `LDPC` 纠错与 `AES` 加密硬件],
    new: true, w: 0.85pt)

  unit(draw, (11.75, 3.16), (13.95, 4.70),
    tiny[*板载 `DRAM`* \
      缓存页映射表 \
      热数据写缓冲 \
      配掉电保护 `PLP`],
    bg: okcol.lighten(90%), c: okcol, w: 0.8pt)

  line((11.47, 3.93), (11.73, 3.93), stroke: 0.8pt + okcol, mark: (start: "stealth", end: "stealth", fill: okcol, scale: 0.55))

  // 多通道并行后端
  let cw = 2.02
  let cg = 0.21
  for c in range(3) {
    let cx = 7.50 + c * (cw + cg)
    let cname = if c < 2 { "通道 " + str(c) } else { "通道 N-1" }
    line((cx + cw / 2, 3.16), (cx + cw / 2, 2.78), stroke: 0.8pt + accent, mark: arrow(accent))
    rect((cx, 0.24), (cx + cw, 2.76), radius: 0.08, fill: white, stroke: 0.75pt + accent)
    content((cx + cw / 2, 2.54), anchor: "center", tiny(text(fill: accent)[*#cname*]))
    unit(draw, (cx + 0.12, 1.48), (cx + cw - 0.12, 2.34),
      tiny[*裸片 Die 0* \ 平面 `0 / 1`], new: true, w: 0.6pt)
    unit(draw, (cx + 0.12, 0.42), (cx + cw - 0.12, 1.28),
      tiny[*裸片 Die 1* \ 平面 `0 / 1`], new: true, w: 0.6pt)
  }
})
