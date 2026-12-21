// 二维 16x16 脉动阵列（时间归约）与三维 16^3 Cube（空间归约）的定量权衡。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  box_role(draw, (0.0, 1.25), (5.5, 3.85), align(center)[#small[*二维 16×16 脉动阵列（时间归约）*] \ #tiny[256 个乘法器，归约沿列走 16 拍\ 每拍读 16 元素（256 位），复用 16 倍\ 含 30 拍填充排空，微切片 6016 拍（68.1%）]], role: c_mem)
  line((5.65, 2.55), (6.55, 2.55), stroke: 1.1pt + c_comp, mark: arrow(c_comp))
  content((6.1, 2.95), tiny[归约进\ 空间])
  box_role(draw, (6.7, 1.25), (12.4, 3.85), align(center)[#small[*三维 16×16×16 Cube（空间归约）*] \ #tiny[4096 个乘法器 + 256 棵 16 路加法树\ 每拍读 16×16 块（4096 位），复用仍 16 倍\ 零填充排空，微切片 256 拍（100.0%）]], role: c_comp)
  content((6.2, 0.55), tiny[空间归约使单拍吞吐扩 16 倍并消除填充排空，但乘法器与 L0A 带宽同步扩大 16 倍，操作数复用比保持为边长 16])
})
