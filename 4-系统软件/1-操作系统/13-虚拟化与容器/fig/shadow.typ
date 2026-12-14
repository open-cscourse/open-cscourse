// 第 1 步：两次地址翻译的两种做法。左边是影子页表，监控器合成一张客户虚拟到宿主物理的
// 表装进硬件；右边是硬件两级页表，蓝色方格是一次翻译要走的访存，编号就是它的次序。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：影子页表
  content((2.2, 4.9), anchor: "south", small[*影子页表*])
  unit(draw, (0, 4.0), (4.4, 4.6), small[客户机自己的页表：客户虚拟 → 客户物理])
  unit(draw, (0, 3.1), (4.4, 3.7), small[监控器的那一张：客户物理 → 宿主物理])
  unit(draw, (0, 1.9), (4.4, 2.8), small[监控器合成的影子页表\ 客户虚拟 → 宿主物理，装进硬件], new: true)
  line((2.2, 4.0), (2.2, 2.8), stroke: 0.9pt + accent, mark: arrow(accent))
  line((3.6, 3.1), (3.6, 2.8), stroke: 0.9pt + accent, mark: arrow(accent))
  content((2.2, 1.6), anchor: "north", text(size: 6.5pt, fill: warn)[
    代价：客户机改自己的表、换自己的表，\ 监控器都要截获下来再合成一遍])
  content((2.2, 0.55), anchor: "north", small[硬件只走四级，每次翻译 4 次访存])

  // 右：硬件两级页表
  content((8.25, 5.5), anchor: "south", small[*硬件两级页表*])
  let gx = 6.4
  let labels = ([取客户第 4 级], [取客户第 3 级], [取客户第 2 级], [取客户第 1 级], [最终客户物理])
  for r in range(5) {
    let y = 4.3 - r * 0.62
    content((gx - 0.15, y + 0.2), anchor: "east", tiny(labels.at(r)))
    for c in range(if r == 4 { 4 } else { 5 }) {
      let n = r * 5 + c + 1
      let last = c == 4
      rect((gx + c * 0.8, y), (gx + c * 0.8 + 0.5, y + 0.42), radius: 0.06,
        stroke: 0.6pt + (if last { ink } else { accent }),
        fill: if last { grey } else { accent.lighten(80%) })
      content((gx + c * 0.8 + 0.25, y + 0.21), tiny[#n])
    }
  }
  for c in range(4) {
    content((gx + c * 0.8 + 0.25, 4.84), anchor: "south", tiny[嵌套\ 第 #(4 - c) 级])
  }
  content((gx + 4 * 0.8 + 0.25, 4.84), anchor: "south", tiny[客户\ 页表])
  content((gx, 1.6), anchor: "north-west", small[
    每走一步客户页表，先要把它的客户物理地址\ 用嵌套页表翻一遍，最坏一次翻译 24 次访存])
  content((gx, 0.55), anchor: "north-west", text(size: 6.5pt, fill: good)[
    换来的是客户机改表、换表都不再陷出])
})
