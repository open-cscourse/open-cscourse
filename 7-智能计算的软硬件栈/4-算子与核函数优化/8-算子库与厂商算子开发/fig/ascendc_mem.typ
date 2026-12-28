// 7.4.8 达芬奇 AI Core 物理存储层次与 Ascend C 张量、逻辑位置 TPosition 及队列映射。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左侧 片外全局存储 GM (0 .. 2.68)
  unit(draw, (0, 1.32), (2.68, 6.45),
    align(center)[*片外全局存储* \ #small[(Global Memory)] \ #v(5pt)
      #text(fill: accent)[*`GlobalTensor`*] \ #v(4pt)
      #tiny[高带宽内存 HBM \ 与片上共享 L2 \ 存放核间输入输出 \ 寻址需 32 字节对齐]],
    bg: grey.lighten(30%), c: ink, w: 0.85pt)

  // 右侧 AI Core 核内显式片上存储总框 (3.48 .. 14.20)
  rect((3.48, 1.32), (14.20, 6.45), radius: 0.12, fill: grey.lighten(55%), stroke: 0.85pt + ink)
  content((8.84, 6.16), anchor: "center", [*达芬奇 AI Core 核内显式片上存储（`LocalTensor` 驻留空间）*])

  // 上半部分 矩阵计算通路 L1 -> L0A/L0B -> Cube -> L0C
  rect((3.72, 3.72), (13.98, 5.86), radius: 0.10, fill: white, stroke: 0.65pt + ink.lighten(40%))
  content((8.85, 5.62), anchor: "center", tiny(text(fill: ink.lighten(15%))[*矩阵计算通路（16³ Cube 流水线）*]))

  unit(draw, (3.92, 3.90), (6.16, 5.36),
    align(center)[#text(fill: accent)[*L1 缓冲*] \
      #tiny[位置 `A1` 与 `B1` \ 暂存左右矩阵大块]],
    new: true)

  unit(draw, (6.82, 4.70), (9.06, 5.38),
    align(center)[#tiny[#text(fill: accent)[*L0A (`A2`)*] 左分块]],
    new: true)
  unit(draw, (6.82, 3.88), (9.06, 4.56),
    align(center)[#tiny[#text(fill: accent)[*L0B (`B2`)*] 右分块]],
    new: true)

  line((6.16, 4.98), (6.80, 5.04), stroke: 0.75pt + accent, mark: arrow(accent))
  line((6.16, 4.28), (6.80, 4.22), stroke: 0.75pt + accent, mark: arrow(accent))
  content((6.48, 4.63), anchor: "center", tiny[MTE1])

  unit(draw, (9.56, 3.90), (11.46, 5.36),
    align(center)[*16³ Cube* \ #tiny[每拍 4096 次 \ FP16 乘加]],
    bg: warn.lighten(92%), c: warn)

  line((9.06, 5.04), (9.54, 4.82), stroke: 0.75pt + warn, mark: arrow(warn))
  line((9.06, 4.22), (9.54, 4.44), stroke: 0.75pt + warn, mark: arrow(warn))

  unit(draw, (11.94, 3.90), (13.80, 5.36),
    align(center)[#text(fill: accent)[*累加器 L0C*] \
      #tiny[逻辑位置 `CO1` \ FP32 部分和驻留]],
    new: true)
  line((11.46, 4.63), (11.92, 4.63), stroke: 0.75pt + warn, mark: arrow(warn))

  // 下半部分 统一缓冲 UB 与向量计算及唯一写回出口
  rect((3.72, 1.46), (13.98, 3.34), radius: 0.10, fill: white, stroke: 0.65pt + ink.lighten(40%))
  content((8.85, 3.12), anchor: "center", tiny(text(fill: ink.lighten(15%))[*统一缓冲（Unified Buffer）向量计算与核外写回出口*]))

  unit(draw, (3.92, 1.60), (6.30, 2.90),
    align(center)[#text(fill: accent)[*输入区 `VECIN`*] \
      #tiny[`TQue` 双缓冲输入槽 \ 承接 MTE2 搬入数据]],
    new: true)

  unit(draw, (6.82, 1.60), (10.12, 2.90),
    align(center)[*Vector 向量单元* \
      #tiny[结合临时计算区 `VECCALC` \ 执行逐元素激活与归约运算]],
    bg: ok_col.lighten(92%), c: ok_col)

  unit(draw, (10.64, 1.60), (13.80, 2.90),
    align(center)[#text(fill: accent)[*输出区 `VECOUT`*] \
      #tiny[`TQue` 双缓冲输出槽 \ 汇总结果经 MTE3 写回]],
    new: true)

  line((6.30, 2.25), (6.80, 2.25), stroke: 0.75pt + ok_col, mark: arrow(ok_col))
  line((10.12, 2.25), (10.62, 2.25), stroke: 0.75pt + ok_col, mark: arrow(ok_col))

  // L0C 累加结果随路量化激活下移至统一缓冲输出区
  line((12.87, 3.90), (12.87, 2.92), stroke: 0.75pt + accent, mark: arrow(accent))
  content((12.74, 3.53), anchor: "east", tiny[随路格式转换])

  // 片外 GM 与核内 MTE2 / MTE3 搬运通路
  line((2.68, 4.63), (3.90, 4.63), stroke: 0.85pt + accent, mark: arrow(accent))
  content((3.08, 4.88), anchor: "center", tiny(text(fill: accent)[*MTE2*]))

  line((2.68, 2.48), (3.90, 2.48), stroke: 0.85pt + accent, mark: arrow(accent))
  content((3.08, 2.72), anchor: "center", tiny(text(fill: accent)[*MTE2*]))

  line((12.22, 1.60), (12.22, 1.18), (3.08, 1.18), (3.08, 1.82), (2.70, 1.82),
    stroke: 0.85pt + warn, mark: arrow(warn))
  content((7.65, 1.02), anchor: "center", tiny(text(fill: warn)[*MTE3 统一写回全局存储通路*]))

  // 底部 TPipe 与 TQue 统一资源管理横幅
  unit(draw, (0, 0.04), (14.20, 0.84),
    align(center)[#text(fill: accent)[*`TPipe` 管道与 `TQue` 队列资源管理*] \
      #tiny[核函数初始化阶段静态切分片上单缓冲或双缓冲槽位，借入队与出队原语自动插入跨单元硬件事件同步]],
    new: true, w: 0.8pt)
})
