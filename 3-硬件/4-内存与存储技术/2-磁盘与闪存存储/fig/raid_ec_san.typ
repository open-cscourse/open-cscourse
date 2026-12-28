// 3.4.2 RAID 5 分布式校验与小写惩罚、纠删码及存储网络分层图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏外框 (0 .. 6.95)
  rect((0, 0), (6.95, 6.25), radius: 0.12, fill: grey.lighten(60%), stroke: 0.8pt + ink)
  content((3.47, 5.92), anchor: "center", [*RAID 5 分布式校验与小写读改写惩罚*])

  // 4 盘 RAID 5 轮转布局
  let dx = 1.56
  let x0 = 0.36
  for i in range(4) {
    let cx = x0 + i * dx
    unit(draw, (cx, 5.05), (cx + 1.38, 5.55), tiny[*磁盘 #i*], bg: ink.lighten(88%), w: 0.7pt)
  }
  let rows = (
    (4.38, ("D0", false), ("D1", false), ("D2", false), ("P0", true)),
    (3.72, ("D3", false), ("D4", false), ("P1", true),  ("D5", false)),
    (3.06, ("D6", false), ("P2", true),  ("D7", false), ("D8", false)),
  )
  for (ry, c0, c1, c2, c3) in rows {
    let cells = (c0, c1, c2, c3)
    for j in range(4) {
      let cx = x0 + j * dx
      let (lbl, isp) = cells.at(j)
      unit(draw, (cx, ry), (cx + 1.38, ry + 0.54),
        tiny[*#lbl*],
        bg: if isp { warn.lighten(88%) } else { accent.lighten(90%) },
        c: if isp { warn } else { accent }, w: 0.7pt)
    }
  }
  content((3.47, 2.76), anchor: "center", tiny[校验块 `P0, P1, P2` 轮转散列至各盘，消除单一校验盘写热点])

  // 小写惩罚 4 次物理 I/O 闭环
  rect((0.25, 0.18), (6.70, 2.55), radius: 0.10, fill: white, stroke: 0.8pt + warn)
  content((3.47, 2.30), anchor: "center", small(text(fill: warn)[*单块小写 `D0 -> D0'` 触发 4 次物理盘 I/O*]))

  unit(draw, (0.45, 1.08), (3.32, 2.08),
    tiny[*先发 2 次物理读* \ 读磁盘 0 旧块 `D0` \ 读磁盘 3 旧校验 `P0`],
    new: true, w: 0.7pt)
  unit(draw, (3.62, 1.08), (6.50, 2.08),
    tiny[*再发 2 次物理写* \ 写磁盘 0 新块 `D0'` \ 写磁盘 3 新校验 `P0'`],
    bg: warn.lighten(90%), c: warn, w: 0.7pt)
  line((3.34, 1.58), (3.60, 1.58), stroke: 0.85pt + warn, mark: arrow(warn))

  unit(draw, (0.45, 0.26), (6.50, 0.98),
    tiny[增量异或更新 $P'_0 = P_0 xor D_0 xor D'_0$ \ 满条带整行覆写时可直接算校验，无需预读旧块],
    new: false, w: 0.65pt)

  // 右栏外框 (7.25 .. 14.20)
  rect((7.25, 0), (14.20, 6.25), radius: 0.12, fill: grey.lighten(60%), stroke: 0.8pt + ink)
  content((10.72, 5.92), anchor: "center", [*广义纠删码容错与存储网络分层边界*])

  // 右上 (k+m) Reed-Solomon 纠删码
  rect((7.48, 3.35), (13.98, 5.55), radius: 0.10, fill: white, stroke: 0.75pt + accent)
  content((10.73, 5.28), anchor: "center", small(text(fill: accent)[*里德-所罗门 `(k + m)` 纠删码矩阵编码*]))

  for i in range(4) {
    let bx = 7.68 + i * 0.92
    unit(draw, (bx, 4.30), (bx + 0.80, 5.00), tiny[*数据* \ $D_#(i+1)$], new: true, w: 0.65pt)
  }
  content((11.55, 4.65), anchor: "center", tiny[伽罗瓦域\ 编码])
  line((11.32, 4.65), (11.82, 4.65), stroke: 0.8pt + accent, mark: arrow(accent))
  for j in range(2) {
    let bx = 11.92 + j * 0.95
    unit(draw, (bx, 4.30), (bx + 0.82, 5.00), tiny[*校验* \ $C_#(j+1)$], bg: warn.lighten(90%), c: warn, w: 0.65pt)
  }
  content((10.73, 3.82), anchor: "center",
    tiny[任意损坏 $m$ 块皆可由任选 $k$ 块线性重构 \ 如 `(8+3)` 冗余仅 `37.5%`，修复单块需读 $k$ 块])

  // 右下 DAS / SAN(NVMe-oF) / NAS 三栏对比
  let sw = 2.02
  let sg = 0.22
  let sx0 = 7.48
  unit(draw, (sx0, 0.22), (sx0 + sw, 3.08),
    align(center)[*直连 DAS* \ #v(3pt)
      #tiny[主机侧文件系统 \ 经本地总线 \ `PCIe / SATA` \ 直控本机盘 \ 延迟最低 \ 难以跨机池化]],
    new: false, w: 0.75pt)

  unit(draw, (sx0 + sw + sg, 0.22), (sx0 + 2 * sw + sg, 3.08),
    align(center)[#text(fill: accent)[*网络块 SAN*] \ #v(3pt)
      #tiny[主机侧文件系统 \ 经 `FC` 或远程 \ `NVMe-oF(RDMA)` \ 导出远程块设备 \ 附加仅十微秒 \ 弹性裸块共享]],
    new: true, w: 0.8pt)

  unit(draw, (sx0 + 2 * (sw + sg), 0.22), (sx0 + 3 * sw + 2 * sg, 3.08),
    align(center)[*网络文件 NAS* \ #v(3pt)
      #tiny[存储侧文件系统 \ 经以太网导出 \ `NFS / SMB` \ 目录与字节流 \ 多机协同便捷 \ 协议栈较厚]],
    bg: okcol.lighten(92%), c: okcol, w: 0.75pt)
})
