// 阵列边长放大时的利用率分解（64x128x128 微切片实测：S=256 反而慢于 S=128）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((2.6, 3.7), small[*微切片有效吞吐（MAC/拍）*])
  let rows = (
    ([16 × 16], 174.3, 68.1, c_mem),
    ([64 × 64], 1379.7, 33.7, c_mem),
    ([128 × 128], 3297.4, 20.1, c_comp),
    ([256 × 256], 1826.8, 2.8, c_ctrl),
  )
  for (i, (lbl, tput, u, col)) in rows.enumerate() {
    let y = 2.75 - i * 0.78
    content((1.45, y + 0.24), anchor: "east", tiny(lbl))
    let w = calc.max(0.18, tput / 3400.0 * 3.6)
    rect((1.6, y), (1.6 + w, y + 0.48), fill: col.lighten(30%), stroke: 0.7pt + col)
    content((1.6 + w + 0.14, y + 0.24), anchor: "west", tiny[#tput（#u%）])
  }

  let rx = 7.2
  content((rx + 2.4, 3.7), small[*S=128 vs S=256 利用率因子*])
  box_role(draw, (rx, 2.15), (rx + 4.8, 3.25), align(center)[#tiny[*大维度 LLM 预填充（M=2048, K=N=4096）*] \ #tiny[S=128 利用率 89.0%，S=256 利用率 80.1%]], role: c_comp)
  box_role(draw, (rx, 0.75), (rx + 4.8, 1.85), align(center)[#tiny[*窄维度算子（M=K=N=64）*] \ #tiny[S=128 仅 5.0%，S=256 暴跌至 0.7%（差 7 倍）]], role: c_ctrl)
  content((rx + 2.4, 0.25), tiny[TPU v2 起回调至 128×128，生产利用率 20% 升至 51%])
})
