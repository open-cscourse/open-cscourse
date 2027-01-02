// FM-Index 与伯罗斯-惠勒变换（BWT）的 O(|P|) 反向精确查找与末列-首列保序映射
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 8.0), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 7.62), anchor: "center", [FM-Index 压缩索引与反向区间收缩（参考串 ACGTAC\$）])

  rect((0.4, 2.15), (7.6, 7.1), radius: 0.12, fill: white, stroke: 0.75pt + blue)
  content((4.0, 6.72), anchor: "center", small(text(fill: blue)[排序循环移位矩阵（SA, F, BWT）]))

  content((1.2, 6.1), anchor: "center", tiny(text(fill: slate)[行]))
  content((2.3, 6.1), anchor: "center", tiny(text(fill: slate)[SA]))
  content((3.4, 6.1), anchor: "center", tiny(text(fill: blue)[首 F]))
  content((5.1, 6.1), anchor: "center", tiny(text(fill: slate)[后缀]))
  content((6.7, 6.1), anchor: "center", tiny(text(fill: orange)[末 L]))
  line((0.7, 5.82), (7.3, 5.82), stroke: 0.6pt + border)

  let rows = (
    ("0", "6", "$", "$ACGTA", "C"),
    ("1", "4", "A", "AC$ACG", "T"),
    ("2", "0", "A", "ACGTAC", "$"),
    ("3", "5", "C", "C$ACGT", "A"),
    ("4", "1", "C", "CGTAC$", "A"),
    ("5", "2", "G", "GTAC$A", "C"),
    ("6", "3", "T", "TAC$AC", "G"),
  )
  for (i, r) in rows.enumerate() {
    let y = 5.45 - i * 0.48
    if i == 1 or i == 2 {
      rect((0.75, y - 0.21), (7.25, y + 0.21), fill: green_bg, stroke: none)
    } else if i == 3 or i == 4 {
      rect((0.75, y - 0.21), (7.25, y + 0.21), fill: blue_bg, stroke: none)
    }
    content((1.2, y), anchor: "center", tiny(r.at(0)))
    content((2.3, y), anchor: "center", tiny(r.at(1)))
    content((3.4, y), anchor: "center", tiny(text(fill: blue, r.at(2))))
    content((5.1, y), anchor: "center", tiny(raw(r.at(3))))
    content((6.7, y), anchor: "center", tiny(text(fill: orange, r.at(4))))
  }

  rect((8.1, 2.15), (17.2, 7.1), radius: 0.12, fill: white, stroke: 0.75pt + green)
  content((12.65, 6.72), anchor: "center", small(text(fill: green)[反向查找 P = AC（从右向左收缩）]))

  boxnode(draw, (8.5, 5.45), (16.8, 6.3),
    tiny[初始 $[0, 7)$，更新：$l' = C[c] + "Occ"(c, l)$],
    bg: slate_bg, c: slate)

  line((12.65, 5.45), (12.65, 4.95), stroke: 0.85pt + blue, mark: arrow(blue))

  boxnode(draw, (8.5, 3.95), (16.8, 4.95),
    tiny(text(fill: blue)[步 1 读 C：$C["C"]=3$，收缩至 $[3, 5)$\ 对应两行 C 开头后缀（蓝底）]),
    bg: blue_bg, c: blue)

  line((12.65, 3.95), (12.65, 3.45), stroke: 0.85pt + green, mark: arrow(green))

  boxnode(draw, (8.5, 2.4), (16.8, 3.45),
    tiny(text(fill: green)[步 2 读 A：$C["A"]=1$，$"Occ"("A",3)=0, "Occ"("A",5)=2$\ 收缩至 $[1, 3)$，$"SA"[1..2]={4, 0}$ 命中]),
    bg: green_bg, c: green)

  boxnode(draw, (0.4, 0.35), (8.6, 1.75),
    tiny(text(fill: blue)[仅存压缩 BWT、C 表与检查点 Occ\ 人类索引 2–4 GiB，步数严格 $O(|P|)$]),
    bg: blue_bg, c: blue)

  boxnode(draw, (9.0, 0.35), (17.2, 1.75),
    tiny(text(fill: redc)[每步指针大跨度伪随机跳转，穿透末级缓存\ 呈延迟受限型随机 DRAM 访存]),
    bg: red_bg, c: redc)
})
