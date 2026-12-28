// 步长与偏移解耦逻辑视图和物理存储，右侧给出 2048x2048 单精度矩阵加法的实测访存代价与紧凑化权衡。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左半部分 同一块 12 元素连续缓冲区与三组零拷贝视图元数据
  content((0.0, 4.55), anchor: "west", text(weight: "bold", fill: accent)[零拷贝步长寻址公式 $k = "offset" + sum_m i_m dot "stride"[m]$])
  content((0.0, 4.0), anchor: "west", tiny[物理缓冲区 buf（12 个连续元素）])
  for k in range(12) {
    let x = k * 0.55
    let hi = k == 1 or k == 2 or k == 5 or k == 6
    rect((x, 3.38), (x + 0.50, 3.80), radius: 0.05,
      stroke: 0.7pt + if hi { accent } else { ink },
      fill: if hi { accent.lighten(84%) } else { grey })
    content((x + 0.25, 3.59), tiny[#k])
  }

  // 三个视图小面板（双行居中标题，留足横向间距）
  // 1. 原张量 3x4
  content((1.00, 2.95), align(center)[#tiny[原视图 (3, 4)]\ #tiny[步长 (4, 1)]])
  for r in range(3) {
    for c in range(4) {
      let x = c * 0.50
      let y = 2.12 - r * 0.43
      let k = 4 * r + c
      rect((x, y), (x + 0.46, y + 0.37), radius: 0.04, stroke: 0.6pt + ink, fill: white)
      content((x + 0.23, y + 0.185), tiny[#k])
    }
  }
  content((1.00, 0.92), anchor: "north", tiny[相邻下标差 1])

  // 2. 转置视图 4x3
  let x1 = 2.48
  content((x1 + 0.74, 2.95), align(center)[#text(size: 5.8pt, fill: accent)[转置 (4, 3)]\ #text(size: 5.8pt, fill: accent)[步长 (1, 4)]])
  for r in range(4) {
    for c in range(3) {
      let x = x1 + c * 0.50
      let y = 2.18 - r * 0.38
      let k = r + 4 * c
      rect((x, y), (x + 0.46, y + 0.33), radius: 0.04, stroke: 0.6pt + accent, fill: accent.lighten(92%))
      content((x + 0.23, y + 0.165), tiny[#k])
    }
  }
  content((x1 + 0.74, 0.92), anchor: "north", text(size: 5.8pt, fill: warn)[同行跨越步长 4])

  // 3. 零步长广播 3x4（底层仅 4 元素偏置 b0..b3）
  let x2 = 4.46
  content((x2 + 1.00, 2.95), align(center)[#text(size: 5.8pt, fill: accent)[广播 (3, 4)]\ #text(size: 5.8pt, fill: accent)[步长 (0, 1)]])
  for r in range(3) {
    for c in range(4) {
      let x = x2 + c * 0.50
      let y = 2.12 - r * 0.43
      rect((x, y), (x + 0.46, y + 0.37), radius: 0.04,
        stroke: (paint: accent, thickness: 0.6pt, dash: if r > 0 { "dashed" } else { none }),
        fill: if r == 0 { accent.lighten(84%) } else { white })
      content((x + 0.23, y + 0.185), tiny[b#c])
    }
  }
  content((x2 + 1.00, 0.92), anchor: "north", tiny[三行读同一份偏置])

  // 分隔虚线
  line((6.95, 0.45), (6.95, 4.65), stroke: (paint: luma(180), thickness: 0.7pt, dash: "dashed"))

  // 右半部分 2048x2048 单精度矩阵加法实测耗时对比
  let rx = 7.35
  content((rx, 4.55), anchor: "west", text(weight: "bold", fill: ink)[2048×2048 矩阵按元素加法耗时])
  content((rx, 4.05), anchor: "west", tiny[转置后最内层步长 8 KiB，每次读取跨越 64 B 缓存行且阻碍向量化])

  let scale = 0.029
  let bars = (
    ([连续内存向量化快路径], 4.3, accent, [4.3 ms]),
    ([连续内存通用步长循环], 36.0, accent.lighten(45%), [36 ms]),
    ([紧凑化复制一次再走快路径], 89.3, ok.lighten(25%), [85 + 4.3 ms]),
    ([转置非连续视图直接相加], 150.0, warn.lighten(20%), [150 ms]),
  )
  for (idx, (lab, val, col, tag)) in bars.enumerate() {
    let y = 3.30 - idx * 0.76
    content((rx, y + 0.28), anchor: "west", tiny(lab))
    let w = calc.max(0.14, val * scale)
    rect((rx, y - 0.10), (rx + w, y + 0.16), radius: 0.04, fill: col, stroke: 0.5pt + ink)
    content((rx + w + 0.14, y + 0.03), anchor: "west", text(size: 6pt, weight: "bold", fill: ink, tag))
  }
  content((rx, 0.45), anchor: "west", text(size: 5.8pt, fill: accent)[完整复用一次以上时，显式紧凑化复制即可收回成本])
})
