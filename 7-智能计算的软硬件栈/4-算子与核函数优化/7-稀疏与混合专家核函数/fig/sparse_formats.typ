// COO、CSR 与 BSR 稀疏矩阵存储格式演进图
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左侧 4x4 稀疏矩阵示意
  content((1.9, 5.45), anchor: "center", text(fill: gry_s)[4×4 块稀疏矩阵])
  let vals = (
    ("a", "b", "0", "0"),
    ("c", "d", "0", "0"),
    ("0", "0", "e", "f"),
    ("0", "0", "g", "h"),
  )
  for r in range(4) {
    for c in range(4) {
      let v = vals.at(r).at(c)
      let active = v != "0"
      let x0 = 0.1 + c * 0.9
      let y0 = 3.9 - r * 0.9
      card(
        draw,
        (x0, y0),
        (x0 + 0.84, y0 + 0.84),
        if active { text(fill: blue_s)[#v] } else { text(fill: gry_s)[0] },
        bg: if active { blue_f } else { gry_f },
        c: if active { blue_s } else { gry_s.lighten(35%) },
        w: 0.65pt,
        r: 0.06,
      )
    }
  }

  // 右侧三行格式演进
  card(draw, (4.8, 4.1), (8.4, 5.65), text(fill: gry_s)[坐标格式\ COO], bg: gry_f, c: gry_s)
  card(
    draw,
    (8.7, 4.1),
    (17.4, 5.65),
    [`row_idx[nnz]` + `col_idx[nnz]` + `vals[nnz]`\ 逐元存行列双索引，标量随机跳转],
    bg: gry_f,
    c: gry_s,
  )

  card(draw, (4.8, 2.2), (8.4, 3.75), text(fill: blue_s)[压缩行格式\ CSR], bg: blue_f, c: blue_s)
  card(
    draw,
    (8.7, 2.2),
    (17.4, 3.75),
    [`row_ptr[M+1]` + `col_idx[nnz]` + `vals[nnz]`\ 压缩重复行号，右矩阵访存仍不连续],
    bg: blue_f,
    c: blue_s,
  )

  card(draw, (4.8, 0.3), (8.4, 1.85), text(fill: grn_s)[块压缩行格式\ BSR (2×2)], bg: grn_f, c: grn_s)
  card(
    draw,
    (8.7, 0.3),
    (17.4, 1.85),
    [`b_row_ptr[3]` + `b_col_idx[2]` + `b_vals[2×4]`\ 微块共享列号，连续合并驱动张量核心],
    bg: grn_f,
    c: grn_s,
  )

  line((3.85, 4.45), (4.72, 4.88), stroke: 0.75pt + gry_s, mark: arr(gry_s))
  line((3.85, 2.95), (4.72, 2.98), stroke: 0.75pt + blue_s, mark: arr(blue_s))
  line((3.85, 1.55), (4.72, 1.08), stroke: 0.75pt + grn_s, mark: arr(grn_s))
})
