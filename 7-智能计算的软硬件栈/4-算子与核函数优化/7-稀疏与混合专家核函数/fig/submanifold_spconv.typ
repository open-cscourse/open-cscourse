// 三维点云子流形稀疏卷积的规则映射表生成与收集-矩阵乘-散射流水线图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.22
  let gap = 0.36
  let W = 4 * bw + 3 * gap  // 13.96 cm

  let stages = (
    (0, [*1. 活跃体素哈希表*],
      [仅存非空体素坐标与特征\ 空间占用率常低于 5%\ 哈希映射坐标至紧凑序号\ 输出活跃集保持不膨胀], false, ink),
    (1, [*2. 偏移规则映射表*],
      [遍历各卷积核偏移 $delta$\ 查表找双端均活跃配对\ 生成各偏移配对表 $R_k$\ 同分辨率多层共享一张表], true, accent),
    (2, [*3. 收集与紧凑矩阵乘*],
      [中心偏移直接整表矩阵乘\ 非空偏移按表收集特征\ 拼成 $R_k times C_"in"$ 连续块\ 调用稠密张量核心计算], true, warn),
    (3, [*4. 结果散射累加*],
      [将 $R_k times C_"out"$ 乘积块\ 按目标序号散射累加写回\ 空偏移与空白体素零开销\ 消除立方级展开显存爆炸], false, okcol),
  )

  for (idx, title, body, is_hi, col) in stages {
    let x = idx * (bw + gap)
    unit(draw, (x, 1.72), (x + bw, 4.62),
      align(center)[#text(fill: col)[#title] \ #v(4pt) #tiny(body)],
      bg: if col == warn { warn.lighten(92%) } else if col == okcol { okcol.lighten(93%) } else if is_hi { accent.lighten(91%) } else { white },
      c: col, w: 0.85pt)
    if idx < 3 {
      let x_from = x + bw
      let x_to = (idx + 1) * (bw + gap)
      line((x_from + 0.03, 3.17), (x_to - 0.03, 3.17), stroke: 0.85pt + ink, mark: arrow(ink))
    }
  }

  unit(draw, (0, 0.50), (W, 1.45),
    tiny[*工程进阶融合（隐式矩阵乘）* 在高性能点云算子库（如 TorchSparse 与 SpConv）中，邻域收集与结果散射寻址\ 可进一步融合进分块矩阵乘核函数的全局内存加载与写回阶段，省去显式中间收集缓冲区的片外显存往返],
    bg: accent.lighten(95%), c: accent, w: 0.75pt)

  content((W / 2, 0.12), anchor: "center",
    small[规则映射表把三维空间中极其稀疏零散的邻域卷积拆解为一系列不含零行零列的紧凑稠密矩阵乘])
})
