// 并行树形归约演进（无发散连续折半 + 线程束洗牌 + Brent 定理线程粗化）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左半栏：交错取模发散折半 vs 连续下标无冲突折半 + 末端线程束洗牌
  unit(draw, (0, 3.12), (6.88, 5.82), [], bg: warn.lighten(95%), c: warn, w: 0.75pt)
  content((3.44, 5.54), anchor: "center", small(text(fill: warn)[*朴素交错取模折半（严重分支发散）*]))
  for i in range(8) {
    let bx = 0.28 + i * 0.80
    let active = calc.rem(i, 2) == 0
    unit(draw, (bx, 4.60), (bx + 0.68, 5.14), tiny[$x_#i$],
      bg: if active { warn.lighten(84%) } else { grey }, c: if active { warn } else { ink.lighten(40%) })
  }
  for k in range(4) {
    let x0 = 0.62 + (2 * k) * 0.80
    let x1 = 0.62 + (2 * k + 1) * 0.80
    line((x0, 4.60), (x0, 4.10), stroke: 0.75pt + warn, mark: arrow(warn))
    line((x1, 4.60), (x0 + 0.08, 4.10), stroke: 0.65pt + warn, mark: arrow(warn))
    unit(draw, (x0 - 0.34, 3.54), (x0 + 0.34, 4.08), tiny[$T_#(2*k)$], bg: warn.lighten(85%), c: warn)
  }
  content((3.44, 3.32), anchor: "center", tiny[同束内仅偶线程活跃，半数通道空转且伴随存储体冲突])

  unit(draw, (0, 0.10), (6.88, 2.88), [], bg: accent.lighten(94%), c: accent, w: 0.85pt)
  content((3.44, 2.60), anchor: "center", small(text(fill: accent)[*连续下标折半 + 末端线程束寄存器洗牌*]))
  for i in range(8) {
    let bx = 0.28 + i * 0.80
    let active = i < 4
    unit(draw, (bx, 1.74), (bx + 0.68, 2.28), tiny[$s_#i$],
      bg: if active { accent.lighten(82%) } else { white }, c: accent)
  }
  for k in range(4) {
    let x0 = 0.62 + k * 0.80
    let x1 = 0.62 + (k + 4) * 0.80
    line((x0, 1.74), (x0, 1.28), stroke: 0.75pt + accent, mark: arrow(accent))
    line((x1, 1.74), (x0 + 0.10, 1.28), stroke: 0.65pt + accent, mark: arrow(accent))
    unit(draw, (x0 - 0.34, 0.74), (x0 + 0.34, 1.26), tiny[$T_#k$], new: true)
  }
  unit(draw, (3.55, 0.74), (6.60, 1.26),
    tiny[后半线程束整束退出], bg: grey, c: ink.lighten(35%))
  content((3.44, 0.38), anchor: "center", tiny[跨度入 $32$ 内改用寄存器洗牌，省去共享内存与块同步])

  // 右半栏：Brent 定理算法级联（线程粗化）
  unit(draw, (7.20, 0.10), (W, 5.82), [], bg: okc.lighten(95%), c: okc, w: 0.85pt)
  content((10.70, 5.52), anchor: "center", small(text(fill: okc)[*Brent 定理算法级联与线程粗化*]))

  unit(draw, (7.50, 4.22), (13.90, 5.20),
    align(center)[#tiny[*第一级（每线程寄存器跨步累加 $c$ 个元素）* \
      仅启动 $P$ 个线程，线程 $t$ 串行累加 $x_t, x_(t+P), dots$]],
    bg: white, c: okc)

  line((10.70, 4.22), (10.70, 3.78), stroke: 0.8pt + okc, mark: arrow(okc))

  unit(draw, (7.50, 2.80), (13.90, 3.75),
    align(center)[#tiny[*第二级（片上 $P$ 线程折半 + 线程束洗牌）* \
      仅对浓缩后的 $P$ 个局部和执行 $log_2 P$ 拍同步折半]],
    bg: white, c: accent)

  line((10.70, 2.80), (10.70, 2.36), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (7.50, 0.35), (13.90, 2.34),
    align(center)[#tiny[*线程步资源乘积复杂度对比* \
      朴素配置（$c$ 取 $1$，$P$ 取 $N$）耗时 $log_2 N$ 拍 \
      驻留线程步槽位乘积高达 $Theta(N log N)$ \
      粗化配置（$c$ 取 $log_2 N$，$P$ 取 $N slash log_2 N$） \
      总步数约 $2 log_2 N$，线程步槽位压回最优 $Theta(N)$]],
    bg: okc.lighten(88%), c: okc, w: 0.85pt)
})
