// 7.3.3 算子下层循环形态分类与四类图级融合模式合法性边界
#import "common.typ": *
#show: page-setup

#canvas(length: 0.78cm, {
  import draw: *
  let cw = 8.3
  let gx = 0.8

  // 上排左：逐元素单射链融合
  box-node(draw, (0.0, 4.6), (cw, 8.2), [], fill-c: green-bg, stroke-c: green-s, rad: 0.18)
  content((cw / 2, 7.72), anchor: "center", text(fill: green-s, weight: "medium")[1. 单射逐元素链（合法）])
  box-node(draw, (0.55, 5.95), (3.65, 7.15), [`injective` \ #sm[单射或广播]], fill-c: white, stroke-c: green-s)
  line((3.65, 6.55), (4.65, 6.55), stroke: 0.9pt + green-s, mark: arr(green-s))
  box-node(draw, (4.65, 5.95), (7.75, 7.15), [`injective` \ #sm[同坐标内联]], fill-c: green-f, stroke-c: green-s)
  content((cw / 2, 5.20), anchor: "center", sm[坐标一一对应，合入同一重循环])

  // 上排右：单射流入归约融合
  let x1 = cw + gx
  box-node(draw, (x1, 4.6), (x1 + cw, 8.2), [], fill-c: blue-bg, stroke-c: blue-s, rad: 0.18)
  content((x1 + cw / 2, 7.72), anchor: "center", text(fill: blue-s, weight: "medium")[2. 单射流入归约（合法）])
  box-node(draw, (x1 + 0.55, 5.95), (x1 + 3.65, 7.15), [`injective` \ #sm[前驱变换]], fill-c: white, stroke-c: blue-s)
  line((x1 + 3.65, 6.55), (x1 + 4.65, 6.55), stroke: 0.9pt + blue-s, mark: arr(blue-s))
  box-node(draw, (x1 + 4.65, 5.95), (x1 + 7.75, 7.15), [`reduction` \ #sm[块内归约]], fill-c: blue-f, stroke-c: blue-s)
  content((x1 + cw / 2, 5.20), anchor: "center", sm[读取元素时在寄存器内顺带求值])

  // 下排左：密集核心接单射尾声
  box-node(draw, (0.0, 0.4), (cw, 4.0), [], fill-c: blue-bg, stroke-c: blue-s, rad: 0.18)
  content((cw / 2, 3.52), anchor: "center", text(fill: blue-s, weight: "medium")[3. 密集核心接尾声（合法）])
  box-node(draw, (0.55, 1.75), (3.65, 2.95), [`opaque` \ #sm[矩阵乘或卷积]], fill-c: white, stroke-c: blue-s)
  line((3.65, 2.35), (4.65, 2.35), stroke: 0.9pt + blue-s, mark: arr(blue-s))
  box-node(draw, (4.65, 1.75), (7.75, 2.95), [`injective` \ #sm[写回尾声]], fill-c: blue-f, stroke-c: blue-s)
  content((cw / 2, 1.00), anchor: "center", sm[累加结束后在寄存器出口内联])

  // 下排右：连续密集核心阻断
  box-node(draw, (x1, 0.4), (x1 + cw, 4.0), [], fill-c: orange-bg, stroke-c: red-s, rad: 0.18)
  content((x1 + cw / 2, 3.52), anchor: "center", text(fill: red-s, weight: "medium")[4. 双密集核心串联（阻断）])
  box-node(draw, (x1 + 0.55, 1.75), (x1 + 3.65, 2.95), [`opaque` \ #sm[首层 `MatMul`]], fill-c: white, stroke-c: red-s)
  line((x1 + 3.65, 2.35), (x1 + 4.65, 2.35), stroke: (paint: red-s, thickness: 1.0pt, dash: "dashed"), mark: arr(red-s))
  box-node(draw, (x1 + 4.65, 1.75), (x1 + 7.75, 2.95), [`opaque` \ #sm[次层 `MatMul`]], fill-c: red-f, stroke-c: red-s)
  content((x1 + cw / 2, 1.00), anchor: "center", sm(text(fill: red-s)[需跨线程块同步且超片上容量]))
})
