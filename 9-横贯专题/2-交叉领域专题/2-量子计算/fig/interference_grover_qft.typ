// Grover 振幅干涉放大与 Shor 量子傅里叶变换周期干涉机理
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左面板：Grover 振幅放大
  rect((0, 0), (8.6, 7.6), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((4.3, 7.18), anchor: "center", text(fill: blue)[Grover 振幅干涉放大（N = 16，3 轮达 96.1%）])

  // 阶段 1：均匀叠加
  rect((0.35, 5.15), (8.25, 6.75), radius: 0.1, fill: white, stroke: 0.7pt + border)
  content((2.4, 6.38), anchor: "center", small(text(fill: slate)[1. 均匀叠加态 $|s chevron.r$]))
  line((0.65, 5.45), (7.95, 5.45), stroke: 0.7pt + slate)
  for i in range(6) {
    let x = 1.0 + i * 1.15
    let col = if i == 3 { green } else { blue }
    let bgc = if i == 3 { green_bg } else { blue_bg }
    rect((x, 5.45), (x + 0.55, 5.95), fill: bgc, stroke: 0.75pt + col)
  }
  content((4.72, 6.18), anchor: "center", tiny(text(fill: green)[目标 $x^*$]))

  // 阶段 2：相位翻转
  rect((0.35, 2.85), (8.25, 4.75), radius: 0.1, fill: white, stroke: 0.7pt + border)
  content((2.95, 4.42), anchor: "center", small(text(fill: redc)[2. 相位预言机翻转目标符号]))
  line((0.65, 3.65), (7.95, 3.65), stroke: 0.7pt + slate)
  line((0.65, 3.92), (7.95, 3.92), stroke: (paint: orange, thickness: 0.75pt, dash: "dashed"))
  content((7.35, 4.18), anchor: "center", tiny(text(fill: orange)[均值 $overline(alpha)$]))
  for i in range(6) {
    let x = 1.0 + i * 1.15
    if i == 3 {
      rect((x, 3.12), (x + 0.55, 3.65), fill: red_bg, stroke: 0.8pt + redc)
    } else {
      rect((x, 3.65), (x + 0.55, 4.15), fill: blue_bg, stroke: 0.75pt + blue)
    }
  }

  // 阶段 3：均值反射
  rect((0.35, 0.35), (8.25, 2.45), radius: 0.1, fill: white, stroke: 0.7pt + border)
  content((2.95, 2.12), anchor: "center", small(text(fill: green)[3. 扩散反射 $2overline(alpha) - alpha_x$ 放大]))
  line((0.65, 0.75), (7.95, 0.75), stroke: 0.7pt + slate)
  for i in range(6) {
    let x = 1.0 + i * 1.15
    if i == 3 {
      rect((x, 0.75), (x + 0.55, 2.18), fill: green_bg, stroke: 0.9pt + green)
    } else {
      rect((x, 0.75), (x + 0.55, 0.95), fill: blue_bg, stroke: 0.7pt + slate)
    }
  }
  content((6.75, 1.55), anchor: "center", tiny(text(fill: green)[目标相长\ 错项相消]))

  // 右面板：Shor QFT 周期干涉
  rect((9.0, 0), (17.6, 7.6), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((13.3, 7.18), anchor: "center", text(fill: accent)[Shor 算法与 QFT 周期频率干涉])

  boxnode(draw, (9.4, 5.45), (17.2, 6.72),
    small(text(fill: blue)[受控模幂态：$1/sqrt(Q) sum_x |x chevron.r |a^x mod M chevron.r$\ 周期为 $r$ 的同余基态纠缠至同一函数值]),
    bg: blue_bg, c: blue)

  line((13.3, 5.45), (13.3, 4.78), stroke: 0.9pt + accent, mark: arrow(accent))
  content((15.25, 5.12), anchor: "center", tiny(text(fill: accent)[施加 QFT（$O(b^2)$ 门）]))

  // 频谱尖峰图
  rect((9.4, 2.2), (17.2, 4.72), radius: 0.1, fill: white, stroke: 0.7pt + border)
  content((13.3, 4.38), anchor: "center", small(text(fill: ink)[频率空间复振幅干涉分布]))
  line((9.75, 2.65), (16.85, 2.65), stroke: 0.75pt + slate)
  for i in range(11) {
    let x = 10.05 + i * 0.62
    if i == 2 or i == 5 or i == 8 {
      rect((x, 2.65), (x + 0.28, 4.05), fill: green_bg, stroke: 0.85pt + green)
    } else {
      rect((x, 2.65), (x + 0.28, 2.78), fill: slate_bg, stroke: 0.6pt + border)
    }
  }
  content((11.43, 2.42), anchor: "center", tiny(text(fill: green)[$Q/r$]))
  content((13.29, 2.42), anchor: "center", tiny(text(fill: green)[$2Q/r$]))
  content((15.15, 2.42), anchor: "center", tiny(text(fill: green)[$3Q/r$]))

  // 底部复杂度边界对比
  boxnode(draw, (9.4, 0.35), (17.2, 1.85),
    small(text(fill: orange)[加速边界：Grover 仅 $Theta(sqrt(N))$，AES-256 稳固\ Shor 仅 $O(b^3)$，攻破 RSA 与椭圆曲线公钥]),
    bg: orange_bg, c: orange)
})
