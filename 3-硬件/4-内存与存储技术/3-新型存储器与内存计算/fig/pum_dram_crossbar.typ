// 存内计算（PUM）机理：左栏 DRAM 子阵列 RowClone 与 Ambit 三行多数表决，右栏阻变交叉阵列模拟乘累加。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左栏 DRAM 子阵列原位批量运算 (0 .. 6.95)
  rect((0, 0), (6.95, 6.25), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.48, 5.95), anchor: "center", text(fill: accent)[*DRAM 子阵列存内批量拷贝与按位逻辑*])

  // 上半：RowClone FPM
  rect((0.20, 3.30), (6.75, 5.62), radius: 0.10, fill: white, stroke: 0.75pt + accent)
  content((3.48, 5.36), anchor: "center", small(text(fill: accent)[*RowClone 同子阵列快速并行整行拷贝*]))
  unit(draw, (0.40, 4.48), (3.10, 5.06), tiny[*第一步、激活源行 $R_"src"$*\ 4 KiB 电荷锁存进灵敏放大器], new: true, w: 0.75pt)
  unit(draw, (3.85, 4.48), (6.55, 5.06), tiny[*第二步、免预充开目标行 $R_"dst"$*\ 放大器强驱动覆写全部 32768 位], bg: okcol.lighten(90%), c: okcol, w: 0.75pt)
  line((3.10, 4.77), (3.85, 4.77), stroke: 0.85pt + accent, mark: arrow(accent))
  unit(draw, (0.40, 3.48), (6.55, 4.25),
    tiny[全程不经片外 64 位内存通道，无 CPU 缓存污染\ 4 KiB 页拷贝或清零延迟缩减逾 11 倍，能耗下降逾 70 倍],
    bg: grey.lighten(40%), c: ink.lighten(30%), w: 0.7pt)

  // 下半：Ambit TRA
  rect((0.20, 0.20), (6.75, 3.10), radius: 0.10, fill: white, stroke: 0.75pt + okcol)
  content((3.48, 2.84), anchor: "center", small(text(fill: okcol)[*Ambit 三行同时激活（TRA）多数表决按位逻辑*]))
  unit(draw, (0.40, 1.62), (3.30, 2.55),
    tiny[*三字线同步导通电荷共享*\ 行 $A$、行 $B$、控制行 $C$ 并联位线\ 至少两格为 1 时位线高于 $V_"DD"/2$],
    new: true, w: 0.75pt)
  unit(draw, (3.65, 1.62), (6.55, 2.55),
    tiny[*全行并行布尔完备门*\ $C$ 取全 0 行得按位与 `AND`\ $C$ 取全 1 行得按位或 `OR`],
    bg: okcol.lighten(90%), c: okcol, w: 0.75pt)
  line((3.30, 2.08), (3.65, 2.08), stroke: 0.85pt + okcol, mark: arrow(okcol))
  unit(draw, (0.40, 0.40), (6.55, 1.38),
    tiny[双触点单元（DCC）引出灵敏放大器互补端实现整行按位取反 `NOT`\ 配合位切片（Bit-Sliced）纵向布局可在子阵列内并行执行整数加减与过滤],
    bg: grey.lighten(40%), c: ink.lighten(30%), w: 0.7pt)

  // 右栏 模拟阻变交叉阵列 (7.25 .. 14.20)
  rect((7.25, 0), (W, 6.25), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.72, 5.95), anchor: "center", text(fill: accent)[*阻变交叉开关阵列模拟矩阵向量乘*])

  // DAC 输入
  for i in range(3) {
    let y = 4.90 - i * 0.92
    unit(draw, (7.48, y - 0.30), (8.75, y + 0.30), tiny[*DAC*\ 电压 $V_#(i+1)$], new: true, w: 0.75pt)
    line((8.75, y), (13.35, y), stroke: 0.85pt + accent)
  }

  // 纵向位线与电导交叉点
  for j in range(3) {
    let x = 9.75 + j * 1.30
    line((x, 5.32), (x, 2.42), stroke: 0.85pt + ink, mark: arrow(ink))
    for i in range(3) {
      let y = 4.90 - i * 0.92
      circle((x, y), radius: 0.22, fill: okcol.lighten(85%), stroke: 0.75pt + okcol)
      content((x, y), anchor: "center", tiny[$G_(#(i+1),#(j+1))$])
    }
    unit(draw, (x - 0.52, 1.62), (x + 0.52, 2.38), tiny[*ADC*\ 量化 $I_#(j+1)$], bg: warn.lighten(90%), c: warn, w: 0.75pt)
  }

  content((13.68, 3.98), anchor: "center", tiny(text(fill: okcol)[欧姆\ 定律\ +\ 基尔\ 霍夫\ 求和]))

  unit(draw, (7.48, 0.20), (13.98, 1.42),
    align(center)[*单步原位模拟乘累加 $I_j = sum_i V_i G_(i,j)$ 与工程瓶颈*\
      #tiny[高分辨率 ADC 与 DAC 占据阵列宏逾六成面积与功耗\ 导线压降、电导漂移与热噪声将有效精度限制在 4 至 8 比特]],
    bg: white, c: warn, w: 0.8pt)
})
