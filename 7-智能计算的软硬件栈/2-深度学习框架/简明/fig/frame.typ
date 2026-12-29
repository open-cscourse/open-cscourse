// 7.2 深度学习框架简明版：带账本的张量与可逆走的计算图（stage 0..6）
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)

#canvas(length: 0.8cm, {
  import draw: *
  let m = (end: ">", fill: ink, scale: 0.7)
  let ma = (end: ">", fill: accent, scale: 0.7)
  let mb = (end: ">", fill: bad, scale: 0.7)

  if stage == 0 {
    // 顶部：三张只存元数据的视图卡片，全部指向底下同一条一维缓冲区
    let cards = (
      (0.0, [原张量 $3 times 4$], [步长 $(4, 1)$，偏移 $0$], false),
      (4.8, [转置视图 $4 times 3$], [步长 $(1, 4)$，偏移 $0$], true),
      (9.6, [广播视图 $3 times 4$], [步长 $(0, 1)$，复用首行], true),
    )
    for (x, t1, t2, hi) in cards {
      rect((x, 2.2), (x + 4.0, 3.8), radius: 0.1,
        stroke: 1.2pt + if hi { accent } else { ink },
        fill: if hi { accent.lighten(86%) } else { luma(244) })
      content((x + 2.0, 3.3), text(size: 8.5pt, fill: if hi { accent } else { ink }, t1))
      content((x + 2.0, 2.65), text(size: 7.8pt, t2))
      line((x + 2.0, 2.2), (6.8, 1.05), stroke: 1.1pt + if hi { accent } else { ink },
        mark: if hi { ma } else { m })
    }
    // 底下唯一的一维连续缓冲区
    content((-0.3, 0.5), anchor: "east", text(size: 8.5pt)[一维连续内存])
    for i in range(12) {
      let x = i * 1.13
      rect((x, 0.05), (x + 1.13, 0.95), stroke: 0.9pt + ink,
        fill: if i < 4 { accent.lighten(76%) } else { luma(248) })
      content((x + 0.565, 0.5), text(size: 7.5pt)[#i])
    }
    content((6.8, -0.65), text(size: 8.3pt, fill: accent)[转置和广播只改纸头上的步长，底层一字节也不复制；跨大步长反复读时再按需重排紧凑化])
  } else if stage == 1 {
    // 上半：模块树汇总参数 -> 独立优化器；下半：两级分派表 + 按设备隔离的缓存式内存池 -> 异构设备
    rect((0.0, 2.4), (5.6, 4.0), radius: 0.1, stroke: 1.2pt + ink, fill: luma(244))
    content((2.8, 3.5), text(size: 8.5pt)[嵌套模块树])
    content((2.8, 2.85), text(size: 7.8pt)[汇总可训练参数与无梯度缓冲区])
    line((5.6, 3.2), (7.6, 3.2), stroke: 1.2pt + accent, mark: ma)
    content((6.6, 3.6), text(size: 7.5pt, fill: accent)[参数与梯度列表])
    rect((7.6, 2.4), (12.8, 4.0), radius: 0.1, stroke: 1.2pt + accent, fill: accent.lighten(86%))
    content((10.2, 3.5), text(size: 8.5pt, fill: accent)[独立的优化器])
    content((10.2, 2.85), text(size: 7.8pt)[自己保管一阶矩、二阶矩状态])

    line((2.8, 2.4), (2.8, 1.45), stroke: 1.1pt + ink, mark: m)
    rect((0.0, 0.0), (5.6, 1.45), radius: 0.1, stroke: 1.2pt + accent, fill: accent.lighten(86%))
    content((2.8, 1.0), text(size: 8.5pt, fill: accent)[两级算子分派表])
    content((2.8, 0.42), text(size: 7.8pt)[按设备与数值类型跳进核函数])

    rect((7.6, 0.0), (12.8, 1.45), radius: 0.1, stroke: 1.2pt + accent, fill: accent.lighten(86%))
    content((10.2, 1.0), text(size: 8.5pt, fill: accent)[缓存式显存池])
    content((10.2, 0.42), text(size: 7.8pt)[释放只回空闲链表，免去同步停顿])

    for (i, d) in ([CPU], [GPU], [专用加速器]).enumerate() {
      let x = i * 4.5
      rect((x, -1.8), (x + 3.8, -0.85), radius: 0.08, stroke: 1pt + ink, fill: luma(243))
      content((x + 1.9, -1.32), text(size: 8.2pt, d))
      line((2.8, 0.0), (x + 1.5, -0.85), stroke: 0.9pt + ink, mark: m)
      line((10.2, 0.0), (x + 2.3, -0.85), stroke: 0.9pt + accent, mark: ma)
    }
  } else if stage == 2 {
    // 1 x 10^9 的极端扁平雅可比矩阵：顺着走算一列 vs 倒着走算整行
    content((-0.4, 1.3), anchor: "east", text(size: 8.5pt)[标量损失 $L$ \ （$m = 1$ 行）])
    let n = 10
    let cw = 1.42
    for i in range(n) {
      let x = i * cw
      let is-col = (i == 2)
      rect((x, 0.8), (x + cw, 1.8), stroke: 0.9pt + ink,
        fill: accent.lighten(82%))
      if i == 7 {
        content((x + cw / 2, 1.3), text(size: 8pt)[...])
      } else {
        let idx = if i < 7 { str(i + 1) } else { if i == 8 { "n-1" } else { "n" } }
        content((x + cw / 2, 1.3), text(size: 7.2pt)[$partial L \/ partial theta_#idx$])
      }
      if is-col {
        rect((x + 0.06, 0.55), (x + cw - 0.06, 2.05), stroke: (paint: bad, thickness: 1.4pt, dash: "dashed"))
      }
    }
    let W = n * cw
    content((W / 2, 2.55), text(size: 8.5pt)[输入参数 $theta_1, theta_2, dots, theta_n$（$n = 10^9$ 列）])
    line((2.5 * cw, 0.5), (2.5 * cw, -0.35), stroke: 1.2pt + bad, mark: mb)
    content((2.5 * cw, -0.75), text(size: 8pt, fill: bad)[顺着走（差分或前向模式）：一遍只拿一列，要走十亿遍])
    line((W, 0.2), (0, 0.2), stroke: 1.5pt + accent, mark: ma)
    content((W / 2, -1.5), text(size: 8.5pt, fill: accent)[倒着走（反向模式）：从 $overline(L) = 1$ 逆着传伴随变量，一遍拿齐整行十亿个偏导])
  } else if stage == 3 {
    // 残差分叉与逆拓扑累加 + 矩阵乘/广播正反对偶
    let nodes = ((0.0, 1.2, [$X$]), (3.2, 2.3, [支路一]), (3.2, 0.1, [支路二]), (6.6, 1.2, [汇合相加]), (9.8, 1.2, [损失 $L$]))
    for (x, y, lab) in nodes {
      rect((x, y - 0.48), (x + 2.1, y + 0.48), radius: 0.1, stroke: 1.1pt + ink, fill: luma(245))
      content((x + 1.05, y), text(size: 8.2pt, lab))
    }
    // 前向细黑箭头
    line((2.1, 1.35), (3.2, 2.2), stroke: 0.9pt + ink, mark: m)
    line((2.1, 1.05), (3.2, 0.2), stroke: 0.9pt + ink, mark: m)
    line((5.3, 2.2), (6.6, 1.35), stroke: 0.9pt + ink, mark: m)
    line((5.3, 0.2), (6.6, 1.05), stroke: 0.9pt + ink, mark: m)
    line((8.7, 1.2), (9.8, 1.2), stroke: 0.9pt + ink, mark: m)
    // 反向蓝箭头
    line((9.8, 0.92), (8.7, 0.92), stroke: 1.3pt + accent, mark: ma)
    line((6.6, 1.55), (5.3, 2.45), stroke: 1.3pt + accent, mark: ma)
    line((6.6, 0.85), (5.3, -0.05), stroke: 1.3pt + accent, mark: ma)
    line((3.2, 2.45), (2.1, 1.55), stroke: 1.3pt + accent, mark: ma)
    line((3.2, -0.05), (2.1, 0.85), stroke: 1.3pt + accent, mark: ma)
    content((1.05, 2.15), text(size: 8pt, fill: accent)[收齐两路后相加])

    rect((-1.1, -1.75), (13.1, -0.75), radius: 0.08, stroke: 1pt + accent, fill: accent.lighten(90%))
    content((6.0, -1.25), text(size: 8.0pt)[$C = A B$ 的反向是 $overline(A) = overline(C) B^top$ 与 $overline(B) = A^top overline(C)$；前向零步长广播的对偶反向是沿该维求和])
  } else if stage == 4 {
    // 64 层网络：全留存 64 份 vs 每 8 层存检查点 + 当前段重算 8 层 = 16 份
    content((-0.3, 1.55), anchor: "east", text(size: 8.3pt)[全留存])
    for i in range(16) {
      let x = i * 0.72
      rect((x, 1.15), (x + 0.66, 1.95), stroke: 0.8pt + bad, fill: bad.lighten(82%))
    }
    content((12.0, 1.55), anchor: "west", text(size: 8.2pt, fill: bad)[64 层激活全占着显存])

    content((-0.3, 0.0), anchor: "east", text(size: 8.3pt)[分段重算])
    for i in range(16) {
      let x = i * 0.72
      let ckpt = calc.rem(i, 4) == 0
      let active = (i >= 8 and i < 12)
      rect((x, -0.4), (x + 0.66, 0.4),
        stroke: if ckpt or active { 1pt + accent } else { 0.6pt + ink.lighten(55%) },
        fill: if ckpt { accent.lighten(58%) } else if active { accent.lighten(84%) } else { white })
    }
    content((12.0, 0.0), anchor: "west", text(size: 8.2pt, fill: accent)[8 个检查点 + 当前段 8 层 = 16 层])
    content((6.8, -1.25), text(size: 8.3pt)[每隔 $sqrt(L)$ 层留一个路标，退到哪一段再局部重算一遍前向，多花不到三分之一算力换四倍显存压缩])
  } else if stage == 5 {
    // 字节码帧入口守卫与图断裂三段接力
    rect((0.0, 0.7), (2.6, 1.8), radius: 0.1, stroke: 1.1pt + ink, fill: luma(244))
    content((1.3, 1.25), text(size: 8.2pt)[函数调用入口])
    line((2.6, 1.25), (3.4, 1.25), stroke: 1.1pt + ink, mark: m)

    rect((3.4, 0.55), (7.1, 1.95), radius: 0.1, stroke: 1.3pt + accent, fill: accent.lighten(86%))
    content((5.25, 1.48), text(size: 8.4pt, fill: accent)[微秒级守卫检查])
    content((5.25, 0.92), text(size: 7.5pt)[核对形状、步长与类型])

    line((7.1, 1.55), (8.2, 2.2), stroke: 1.2pt + accent, mark: ma)
    rect((8.2, 1.75), (13.8, 2.65), radius: 0.1, stroke: 1.2pt + accent, fill: accent.lighten(78%))
    content((11.0, 2.2), text(size: 8.0pt)[命中：直达缓存里的编译整图])

    line((7.1, 0.95), (8.2, 0.25), stroke: 1.1pt + bad, mark: mb)
    rect((8.2, -0.25), (9.8, 0.7), radius: 0.08, stroke: 1pt + accent, fill: accent.lighten(86%))
    content((9.0, 0.22), text(size: 7.6pt)[子图 1])
    rect((10.1, -0.25), (11.9, 0.7), radius: 0.08, stroke: 1pt + bad, fill: bad.lighten(88%))
    content((11.0, 0.22), text(size: 7.6pt, fill: bad)[动态分支])
    rect((12.2, -0.25), (13.8, 0.7), radius: 0.08, stroke: 1pt + accent, fill: accent.lighten(86%))
    content((13.0, 0.22), text(size: 7.6pt)[子图 2])
    line((9.8, 0.22), (10.1, 0.22), stroke: 0.9pt + ink, mark: m)
    line((11.9, 0.22), (12.2, 0.22), stroke: 0.9pt + ink, mark: m)
    content((11.0, -0.85), text(size: 7.9pt)[遇数据分支就地图断裂，退回解释器算完条件再接上下半张编译子图])
  } else if stage == 6 {
    // 逐算子派发气泡 vs 整图下沉单次触发 + 净化后的纯数据流图移交
    content((-0.3, 1.9), anchor: "east", text(size: 8.2pt)[逐个派发])
    for i in range(5) {
      let x = i * 2.3
      rect((x, 1.55), (x + 0.75, 2.25), stroke: 0.9pt + accent, fill: accent.lighten(70%))
      content((x + 0.375, 1.9), text(size: 7.2pt)[核 #(i + 1)])
      if i < 4 {
        rect((x + 0.75, 1.55), (x + 2.3, 2.25), stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"),
          fill: bad.lighten(90%))
        content((x + 1.525, 1.9), text(size: 7pt, fill: bad)[等主机])
      }
    }

    content((-0.3, 0.55), anchor: "east", text(size: 8.2pt)[整图下沉])
    rect((0.0, 0.2), (0.9, 0.9), stroke: 0.9pt + ink, fill: luma(240))
    content((0.45, 0.55), text(size: 7.2pt)[触发])
    for i in range(5) {
      let x = 0.95 + i * 0.78
      rect((x, 0.2), (x + 0.75, 0.9), stroke: 0.9pt + accent, fill: accent.lighten(70%))
      content((x + 0.375, 0.55), text(size: 7.2pt)[核 #(i + 1)])
    }
    content((5.2, 0.55), anchor: "west", text(size: 8pt, fill: accent)[抹平派发气泡，再把原地修改净化成纯数据流图交给编译器])
  }
})
