// 第 2 步：地址空间布局随机化的位数，由 ../code/m2.c 反复启动自己两百次量出来。
#import "common.typ": *
#show: base
#let rows = (("程序代码段", 28, "基准地址加 28 位随机量"),
  ("匿名映射区与 vDSO", 28, "映射区基址减 28 位随机量"),
  ("堆（相对程序基址）", 18, "在 bss 之后 1 GiB 里再随机"),
  ("栈顶", 22, "从栈顶往下减，共 16 GiB"))
#canvas(length: 1cm, {
  import draw: *
  let X(b) = b * 0.21
  for (i, (name, bits, how)) in rows.enumerate() {
    let y = -i * 0.62
    content((-0.15, y + 0.2), anchor: "east", small[#name])
    rect((0, y), (X(bits), y + 0.4), stroke: 0.7pt + accent, fill: accent.lighten(80%))
    content((X(bits) / 2, y + 0.2), tiny[#bits 位])
    content((X(28) + 0.25, y + 0.2), anchor: "west", tiny[#how])
  }
  // 页内的 12 位永远不随机
  rect((-1.2, 0.72), (-0.0, 1.12), stroke: 0.7pt + ink, fill: grey)
  content((-0.6, 0.92), tiny[页内 12 位])
  content((0.1, 0.92), anchor: "west", tiny[随机的那几位都在页号上])
  content((-3.2, -2.75), anchor: "north-west", small[把同一个程序启动两百次，每一段的地址都不重样。])
})
