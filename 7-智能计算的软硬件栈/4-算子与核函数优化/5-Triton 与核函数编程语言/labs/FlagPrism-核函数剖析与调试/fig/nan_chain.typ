// Debugger D-5 与 D-6 捕获 NaN 传播链与二级通道定位示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 4.40
  let gap = 0.50
  let W = 3 * cw + 2 * gap  // 14.20 cm

  // 语句 1
  let x1 = 0
  unit(draw, (x1, 2.35), (x1 + cw, 4.80),
    tiny[*语句一 加载分母张量*\ `d = tl.load(d_ptr + off)`\ #v(2pt)
         *一级摘要*\ `element_count = 16`\ `zero_count = 1, min = 0`\ `inf = 0, nan = 0`],
    new: true, w: 0.85pt)
  unit(draw, (x1, 0.72), (x1 + cw, 2.05),
    tiny[*二级 `.npy` 通道真相*\ 第 3 号通道 `d[3] = 0.0`\ 埋下除零隐患，尚无异常值],
    bg: white, c: accent, w: 0.75pt)

  // 语句 2
  let x2 = cw + gap
  unit(draw, (x2, 2.35), (x2 + cw, 4.80),
    tiny[*语句二 逐元素相除*\ `ratio = x / d`\ #v(2pt)
         *一级摘要（首现 `inf`）*\ `inf = 1, nan = 0`\ `min = -4.0`],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)
  unit(draw, (x2, 0.72), (x2 + cw, 2.05),
    tiny[*二级 `.npy` 通道真相*\ 通道 3 负数除以 0 得 `-inf`\ 通道 0 至 2 及 4 至 7 为负数],
    bg: white, c: warn, w: 0.75pt)

  // 语句 3
  let x3 = 2 * (cw + gap)
  unit(draw, (x3, 2.35), (x3 + cw, 4.80),
    tiny[*语句三 逐元素开方*\ `root = tl.sqrt(ratio)`\ #v(2pt)
         *一级摘要（首现 `nan`）*\ `nan = 8, inf = 0`],
    bg: warn.lighten(86%), c: warn, w: 0.95pt)
  unit(draw, (x3, 0.72), (x3 + cw, 2.05),
    tiny[*二级 `.npy` 通道真相*\ 异常通道下标 `0` 至 `7`（共 8 个）\ 7 个负数与 1 个 `-inf` 开方得 `NaN`],
    bg: white, c: warn, w: 0.75pt)

  line((x1 + cw, 3.58), (x2, 3.58), stroke: 0.9pt + warn, mark: arrow(warn))
  line((x2 + cw, 3.58), (x3, 3.58), stroke: 0.9pt + warn, mark: arrow(warn))
  line((x1 + cw / 2, 2.35), (x1 + cw / 2, 2.05), stroke: 0.7pt + accent)
  line((x2 + cw / 2, 2.35), (x2 + cw / 2, 2.05), stroke: 0.7pt + warn)
  line((x3 + cw / 2, 2.35), (x3 + cw / 2, 2.05), stroke: 0.7pt + warn)

  content((W / 2, 0.20), anchor: "center",
    small[一级报告以低开销将故障锁定到具体语句，二级转储进一步将 8 个 NaN 拆解为除零与负数开方两类根因])
})
