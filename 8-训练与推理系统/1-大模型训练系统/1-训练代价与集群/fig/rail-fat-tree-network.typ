#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#5C6B77")
#let soft-accent = rgb("#E3FAFC")
#let soft-bad = rgb("#FFF5F5")
#let soft-gray = rgb("#F1F5F9")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // Section titles
  content((5.8, 6.15), text(size: 8.8pt, weight: "bold", fill: accent)[东西向 RDMA 计算网 (轨道优化两层胖树)])
  content((14.4, 6.15), text(size: 8.8pt, weight: "bold")[南北向存储与管理网])

  // T2 Spine switches
  for s in range(3) {
    let sx = 0.8 + s * 3.55
    rect((sx, 4.90), (sx + 2.7, 5.65), radius: 2.5pt, fill: soft-gray, stroke: 0.8pt + ink)
    let label = if s == 2 { [T2 脊交换机 K] } else { [T2 脊交换机 #(s)] }
    content((sx + 1.35, 5.28), text(size: 7.7pt, weight: "bold", label))
  }

  // T1 Rail Leaf switches (Rail 0, Rail 1, ..., Rail 7)
  let leaf_xs = (0.5, 4.4, 8.5)
  let leaf_names = ("T1 轨道 0 叶交换", "T1 轨道 1 叶交换", "T1 轨道 7 叶交换")
  for l in range(3) {
    let lx = leaf_xs.at(l)
    let is_r0 = l == 0
    rect(
      (lx, 3.05),
      (lx + 3.0, 3.85),
      radius: 2.5pt,
      fill: if is_r0 { soft-accent } else { white },
      stroke: if is_r0 { 1.0pt + accent } else { 0.8pt + ink },
    )
    content((lx + 1.5, 3.45), text(size: 7.7pt, weight: "bold", fill: if is_r0 { accent } else { ink }, leaf_names.at(l)))

    // Mesh lines to spines
    for s in range(3) {
      let sx = 0.8 + s * 3.55 + 1.35
      line((lx + 1.5, 3.85), (sx, 4.90), stroke: 0.55pt + rgb("#94A3B8"))
    }
  }
  content((7.95, 3.45), text(size: 9pt, weight: "bold")[...])
  rect((2.35, 4.16), (9.45, 4.60), radius: 2pt, fill: white, stroke: none)
  content((5.90, 4.38), text(size: 7.1pt, fill: muted)[叶脊上行链路: 1:1 无阻塞 (或 2:1 超额订阅)])

  // T0 Compute Nodes
  let node_names = ("计算节点 0", "计算节点 1", "计算节点 M")
  for n in range(3) {
    let nx = 0.4 + n * 3.85
    rect((nx, 0.30), (nx + 3.35, 1.85), radius: 3pt, fill: soft-gray, stroke: 0.85pt + ink)
    content((nx + 1.68, 1.55), text(size: 7.8pt, weight: "bold", node_names.at(n)))
    content((nx + 1.68, 1.10), text(size: 7.1pt)[网卡 0..7 (各 50 GB/s)])
    rect((nx + 0.22, 0.42), (nx + 3.13, 0.84), radius: 2pt, fill: soft-accent, stroke: 0.6pt + accent)
    content((nx + 1.68, 0.63), text(size: 6.8pt, fill: accent)[NVSwitch 900 GB/s])

    // Rail 0 highlighted wiring
    line((nx + 0.55, 1.85), (1.4 + n * 0.45, 3.05), stroke: 1.15pt + accent)
    line((nx + 1.55, 1.85), (5.3 + n * 0.45, 3.05), stroke: 0.6pt + muted)
    line((nx + 2.65, 1.85), (9.4 + n * 0.45, 3.05), stroke: 0.6pt + muted)
  }

  rect((0.55, 2.22), (4.55, 2.72), radius: 2pt, fill: white, stroke: 0.6pt + accent)
  content((2.55, 2.47), text(size: 7.2pt, weight: "bold", fill: accent)[同号卡同轨道一跳直达])

  // Vertical physical isolation divider
  line((12.05, 0.2), (12.05, 6.05), stroke: (paint: bad, thickness: 0.9pt, dash: "dashed"))

  // Right: North-South & Storage independent plane
  rect((12.45, 4.35), (16.45, 5.65), radius: 3pt, fill: soft-bad, stroke: 0.8pt + bad)
  content((14.45, 5.22), text(size: 7.8pt, weight: "bold", fill: bad)[独立存储与管理交换网])
  content((14.45, 4.70), text(size: 7.2pt)[普通 TCP 与存储专网])

  rect((12.45, 2.35), (16.45, 3.65), radius: 3pt, fill: white, stroke: 0.8pt + ink)
  content((14.45, 3.22), text(size: 7.7pt, weight: "bold")[并行文件系统与对象库])
  content((14.45, 2.72), text(size: 7.2pt, fill: muted)[检查点落盘 / 镜像 / 监控])

  line((14.45, 4.35), (14.45, 3.65), mark: (end: ">", fill: ink), stroke: 0.85pt + ink)
  line((14.45, 2.35), (14.45, 1.08), (11.6, 1.08), mark: (end: ">", fill: bad), stroke: 0.85pt + bad)
  content((14.45, 0.62), text(size: 7.2pt, fill: bad)[隔离突发 I/O 与梯度通信])
})
