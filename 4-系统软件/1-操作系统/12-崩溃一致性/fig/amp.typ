// 第 3 步：同一串操作（24 个文件各追加 5 个块，共 120 个数据块）在三种模式下写了多少个块、
// 刷了几次盘，数字取自 ../code/c3.c。深色是真正的用户数据，浅色是为一致性多付的那部分。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let u = 0.021
  let rows = ((0, [无日志], 168, 24), (1, [全日志], 384, 48), (2, [只记元数据], 264, 72))
  for (i, label, w, fl) in rows {
    let yy = 2.4 - i * 0.85
    rect((0, yy), (120 * u, yy + 0.55), stroke: 0.7pt + accent, fill: accent.lighten(45%))
    rect((120 * u, yy), (w * u, yy + 0.55), stroke: 0.7pt + accent, fill: accent.lighten(85%))
    content((-0.15, yy + 0.28), anchor: "east", tiny(label))
    content((w * u + 0.15, yy + 0.28), anchor: "west",
      tiny[#w 个块写，#fl 次刷盘，写放大 #calc.round(w / 120, digits: 2)])
  }
  content((120 * u / 2, 3.1), anchor: "south", tiny(text(fill: white, size: 0pt)[.]))
  line((120 * u, 0.5), (120 * u, 3.05), stroke: (dash: "dashed", paint: ink, thickness: 0.6pt))
  content((120 * u, 3.1), anchor: "south", tiny[用户真正要写的 120 个数据块])
})
