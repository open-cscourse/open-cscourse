// 第 3 步：掩码与两条路径先后执行。蓝格子是这一拍有活干的通道，红格子是被屏蔽的通道。
// 为了画得下，图里只画 8 条通道、两条路径各两条指令；指令数由 ../code/g3.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 0.34
  let act = (true, false, true, false, true, false, true, false)
  // 一行：name 是指令名，m 是每条通道是否活跃
  let row(y, name, m, tag) = {
    content((-0.15, y + 0.15), anchor: "east", tiny(name))
    for l in range(8) { lane(draw, l * cw, y, cw - 0.04, 0.3, m.at(l), []) }
    content((8 * cw + 0.2, y + 0.15), anchor: "west", tiny(tag))
  }
  let all = (true,) * 8
  let non = act.map(a => not a)
  row(4.2, [取数], all, [满掩码])
  row(3.8, [分支], all, [算出两条路径各自的掩码])
  row(3.3, [then 第 1 条], act, [])
  row(2.9, [then 第 15 条], act, [这 15 拍里一半通道的输出被丢掉])
  row(2.4, [else 第 1 条], non, [])
  row(2.0, [else 第 5 条], non, [这 5 拍里另一半通道的输出被丢掉])
  row(1.5, [尾部第 1 条], all, [汇合之后恢复满宽])
  row(1.1, [回写], all, [])
  line((-0.5, 3.63), (8 * cw + 3.3, 3.63), stroke: 0.3pt + luma(200))
  line((-0.5, 1.78), (8 * cw + 3.3, 1.78), stroke: 0.3pt + luma(200))
  // 掩码栈
  content((6.4, 4.5), anchor: "north-west", small[掩码栈])
  unit(draw, (6.4, 3.6), (8.3, 4.0), tiny[另一条路径的掩码], new: true)
  content((6.4, 3.5), anchor: "north-west", tiny[分支时压栈，\ 一条路径走完弹出来走另一条，\ 栈空了就回到满掩码])
  content((0.0, 0.85), anchor: "north-west", small[
    一个线程束只有一条指令流，分支把它劈成两半时两条路径只能先后执行。\
    按通道分路时整层要发 51200 条指令，按线程束分路只要 30720 条，\
    而两者的有用工作量完全相同。])
})
