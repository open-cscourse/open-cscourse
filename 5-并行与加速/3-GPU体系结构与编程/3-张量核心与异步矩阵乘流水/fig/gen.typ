// 三代张量核心的数据通路：操作数从哪里来、累加器放在哪里、谁发这条指令。
// 蓝色标出这一代新加的那一段。本图按各代的公开材料画出，不含任何本机实测的数字。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let col(ox, title, who, steps) = {
    content((ox + 1.1, 6.6), small(title))
    content((ox + 1.1, 6.2), text(fill: luma(110), tiny(who)))
    let y = 5.5
    for (lab, bnew, arrow_lab, anew) in steps {
      unit(draw, (ox, y - 0.5), (ox + 2.2, y), tiny(lab), new: bnew)
      if arrow_lab != none {
        let c = if anew { accent } else { ink }
        line((ox + 1.1, y - 0.5), (ox + 1.1, y - 0.95), mark: arrow(c), stroke: 0.7pt + c)
        content((ox + 1.15, y - 0.72), anchor: "west", text(fill: c, tiny(arrow_lab)))
      }
      y -= 0.95
    }
  }
  col(0, [Ampere], [一个线程束发一条], (
    ([全局存储], false, [异步拷贝], true),
    ([共享存储], false, [片段装载], true),
    ([寄存器里的片段], true, [mma.sync], true),
    ([寄存器里的累加器], false, none, false)))
  col(4.3, [Hopper], [一个线程束组发一条], (
    ([全局存储], false, [张量存储加速器], true),
    ([共享存储], false, [矩阵描述符], true),
    ([张量核心直读], true, [wgmma.mma_async], true),
    ([寄存器里的累加器], false, none, false)))
  col(8.6, [Blackwell], [一个线程发起], (
    ([全局存储], false, [张量存储加速器], false),
    ([共享存储], false, [矩阵描述符], false),
    ([张量核心直读], false, [tcgen05.mma], true),
    ([张量内存里的累加器], true, [tcgen05.ld], true),
    ([寄存器], false, none, false)))
  content((3.3, 2.15), anchor: "north",
    tiny[每一代都把操作数往张量核心那一侧推近一步，把累加器从寄存器堆里挪出来一点])
})
