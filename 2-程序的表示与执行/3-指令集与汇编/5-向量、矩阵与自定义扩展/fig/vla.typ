// 宽度不写进指令：同一份二进制每轮先问硬件这一轮能做多少个元素，再按它回答的个数去做。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 中间：同一份二进制
  rect((4.3, 4.0), (8.9, 5.9), radius: 0.1, stroke: 1pt + accent, fill: accent.lighten(92%))
  content((6.6, 5.68), text(size: 6.5pt, fill: accent)[同一份二进制])
  for (i, t) in ("vsetvl  k, avl", "vle     v0, (x)", "vle     v1, (y)",
                 "vfmacc  v2, v0, v1").enumerate() {
    content((4.5, 5.3 - i * 0.33), anchor: "west", mono(t))
  }
  line((4.3, 4.6), (2.4, 3.9), stroke: 0.9pt + accent, mark: arrow(accent))
  line((8.9, 4.6), (10.8, 3.9), stroke: 0.9pt + accent, mark: arrow(accent))
  // 两台宽度不同的机器
  let machine(x0, vlmax, rounds, last, label) = {
    rect((x0, 3.1), (x0 + 4.4, 3.64), radius: 0.08, stroke: 0.9pt + ink, fill: grey)
    content((x0 + 2.2, 3.37), small(label))
    let unitw = 0.115                  // 一个元素画这么宽，两台机器用同一个比例尺
    for r in range(3) {
      let y = 2.5 - r * 0.46
      rect((x0 + 1.0, y), (x0 + 1.0 + vlmax * unitw, y + 0.34), radius: 0.05,
        stroke: 0.8pt + accent, fill: accent.lighten(88%))
      content((x0 + 0.92, y + 0.17), anchor: "east", text(size: 5.5pt)[第 #(r + 1) 轮])
      content((x0 + 1.1 + vlmax * unitw, y + 0.17), anchor: "west",
        text(size: 5.5pt)[vl = #vlmax])
    }
    content((x0 + 1.6, 0.95), text(size: 6pt)[⋮])
    let y = 0.2
    rect((x0 + 1.0, y), (x0 + 1.0 + last * unitw, y + 0.34), radius: 0.05,
      stroke: 0.8pt + warn, fill: warn.lighten(88%))
    content((x0 + 0.92, y + 0.17), anchor: "east", text(size: 5.5pt)[第 #rounds 轮])
    content((x0 + 1.1 + last * unitw, y + 0.17), anchor: "west",
      text(size: 5.5pt, fill: warn)[vl = #last])
  }
  machine(0.0, 8, [126], 3, [一个向量寄存器装 8 个元素])
  machine(6.3, 32, [32], 11, [一个向量寄存器装 32 个元素])
  content((0, -0.35), anchor: "west", small[最后一轮由硬件自己缩短，不必另写尾部代码])
})
