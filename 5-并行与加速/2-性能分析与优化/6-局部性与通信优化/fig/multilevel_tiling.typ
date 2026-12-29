#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (6.9, 7.6), radius: 0.16, fill: gold.lighten(95%), stroke: 0.85pt + gold)
  content((3.45, 7.05), anchor: "center", text(fill: gold)[循环融合省去主存往返])

  box_node(draw, (0.4, 4.05), (6.5, 6.40),
    small[#text(fill: bad)[分立两趟循环] \
      #tiny[写出中间数组 `y` 到主存 \ 下趟再从主存重读 `y`]],
    bg: white, c: bad)

  box_node(draw, (0.4, 0.65), (6.5, 3.45),
    small[#text(fill: okcol)[单趟融合直传] \
      #tiny[中间标量 `t` 驻留寄存器 \ 流数过多需防寄存器溢出]],
    bg: white, c: okcol)

  rect((7.3, 0), (17.5, 7.6), radius: 0.16, fill: accent.lighten(95%), stroke: 0.85pt + accent)
  content((12.4, 7.05), anchor: "center", text(fill: accent)[二维缓存分块工作集驻留与复用])

  rect((7.7, 3.65), (17.1, 6.40), radius: 0.14, fill: white, stroke: 0.8pt + accent)
  content((12.4, 5.98), anchor: "center",
    small[容量约束：$3 times b^2 times 8 "B" <= M$])

  box_node(draw, (8.05, 4.10), (10.65, 5.45),
    tiny[块 $A_(b times b)$ \ 复用 $b$ 次], bg: accent.lighten(86%), c: accent)
  box_node(draw, (11.10, 4.10), (13.70, 5.45),
    tiny[块 $B_(b times b)$ \ 复用 $b$ 次], bg: accent.lighten(86%), c: accent)
  box_node(draw, (14.15, 4.10), (16.75, 5.45),
    tiny[块 $C_(b times b)$ \ 常驻片上], bg: okcol.lighten(84%), c: okcol)

  box_node(draw, (7.7, 1.95), (17.1, 3.20),
    small[主存流量降至 $16 N^3 \/ b$，计算强度 $I(b) = b \/ 8$],
    bg: accent.lighten(88%), c: accent)

  box_node(draw, (7.7, 0.55), (12.15, 1.60),
    tiny[$b = 64$（96 KiB）\ $I = 8.0$ FLOP/B], bg: white, c: accent)
  box_node(draw, (12.55, 0.55), (17.1, 1.60),
    tiny[$b = 128$（384 KiB）\ $I = 16.0 > 15.36$ 越平衡点], bg: okcol.lighten(86%), c: okcol)
})
