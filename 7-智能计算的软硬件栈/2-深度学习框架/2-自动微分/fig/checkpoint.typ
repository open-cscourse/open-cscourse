// 标准反向模式（O(L) 激活显存）与激活重计算 / 分段检查点（O(sqrt(L)) 激活显存）对照图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.0

  // 上半部分：标准反向模式（保存全部中间激活）
  rect((0, 3.45), (W, 6.05), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(60%))
  content((7.0, 5.75), anchor: "center", [*标准反向模式（前向保存全部 $L$ 层中间激活，显存开销 $O(L)$）*])

  let bw = 1.25
  let step = 1.65
  for i in range(8) {
    let x = 0.55 + i * step
    unit(draw, (x, 4.45), (x + bw, 5.20), tiny[第 #(i + 1) 层\ 保存激活], new: true, w: 0.75pt)
    if i < 7 {
      line((x + bw, 4.82), (x + step, 4.82), stroke: 0.75pt + ink, mark: arrow(ink))
    }
  }
  content((7.0, 3.85), anchor: "center", tiny[前向计算完成后所有层的中间激活均驻留显存，反向传播时逐层直接读取并释放（示例取 $L = 8$）])

  // 下半部分：激活重计算（分段检查点，每段仅留边界）
  rect((0, 0.55), (W, 3.15), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((7.0, 2.85), anchor: "center", text(fill: accent)[*激活重计算 / 分段检查点（仅保存段边界检查点，峰值激活显存降至 $O(sqrt(L))$）*])

  for i in range(8) {
    let x = 0.55 + i * step
    let is_ckpt = (i == 0 or i == 3 or i == 6)
    unit(draw, (x, 1.55), (x + bw, 2.30),
      tiny(if is_ckpt [*第 #(i + 1) 层*\ 检查点保留] else [第 #(i + 1) 层\ 前向后丢弃]),
      bg: if is_ckpt { accent.lighten(84%) } else { white },
      c: if is_ckpt { accent } else { ink.lighten(45%) },
      w: if is_ckpt { 0.9pt } else { 0.65pt })
    if i < 7 {
      line((x + bw, 1.92), (x + step, 1.92), stroke: 0.75pt + ink, mark: arrow(ink))
    }
  }
  // 标示反向进入某一段时从最近检查点局部重算
  line((0.55 + 3 * step + bw / 2, 1.55), (0.55 + 3 * step + bw / 2, 1.18),
       (0.55 + 5 * step + bw / 2, 1.18), (0.55 + 5 * step + bw / 2, 1.55),
       stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
  content((0.55 + 4 * step + bw / 2, 0.92), anchor: "center",
    tiny(text(fill: warn)[反向到达本段时，从第 4 层检查点局部重跑前向以重建第 5、6 层激活]))

  content((W / 2, 0.15), anchor: "center",
    small[64 层网络取段长 8 时，峰值激活缓存从 64 降至 16（降为四分之一），代价仅约为多做一遍前向计算])
})
