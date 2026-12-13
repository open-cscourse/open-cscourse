// 第 0 步：手写的那段字节码在栈上走一遍。arg 0 是 40，arg 1 是 60。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let w = 0.9
  let h = 0.38
  let snaps = (
    ("push arg 0", (40,)),
    ("push const 3", (40, 3)),
    ("add", (43,)),
    ("push arg 1", (43, 60)),
    ("push const 1", (43, 60, 1)),
    ("add", (43, 61)),
    ("sub", (-18,)),
    ("pop local 0", ()),
  )
  for (k, s) in snaps.enumerate() {
    let x = k * 1.72
    content((x + w / 2, -0.12), anchor: "north", small(mono(s.at(0))))
    // 栈顶那一格用蓝色：每条指令只动栈顶附近的一两格
    let n = s.at(1).len()
    stack(draw, x, 0.1, w, h, s.at(1).map(v => str(v)),
      hit: if n > 0 { (n - 1,) } else { () })
    line((x, 0.06), (x + w, 0.06), stroke: 0.6pt + ink)
  }
  content((0, 1.75), anchor: "west",
    small[算的是 #mono("local 0 = (arg 0 + 3) - (arg 1 + 1)")，#mono("arg 0") 为 40、#mono("arg 1") 为 60])
})
