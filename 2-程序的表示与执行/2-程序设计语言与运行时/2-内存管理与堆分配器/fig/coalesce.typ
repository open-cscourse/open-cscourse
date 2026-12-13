// 第 1 步：边界标记合并的四种相邻情形。蓝色是被释放的那个块，灰色是它的两个物理邻居，
// 白色是空闲块。有了脚部，四种情形都只要读两个字就能判断，合并也都是常数时间。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let h = 0.62
  let cell(dx, dy, title, pf, nf, after) = {
    content((dx, dy + h + 0.5), anchor: "west", tiny(title))
    // 释放之前
    blk(draw, dx, dy, 0.85, h, tiny(if pf [空闲] else [在用]), alloc: not pf)
    blk(draw, dx + 0.85, dy, 1.0, h, tiny[刚释放 $n$], alloc: false, new: true)
    blk(draw, dx + 1.85, dy, 0.85, h, tiny(if nf [空闲] else [在用]), alloc: not nf)
    line((dx + 2.85, dy + h / 2), (dx + 3.3, dy + h / 2), stroke: 0.8pt + ink,
      mark: arrow(ink))
    // 合并之后
    let x = dx + 3.4
    if after == 1 {
      blk(draw, x, dy, 0.85, h, tiny[在用])
      blk(draw, x + 0.85, dy, 1.0, h, tiny($n$), alloc: false, new: true)
      blk(draw, x + 1.85, dy, 0.85, h, tiny[在用])
    } else if after == 2 {
      blk(draw, x, dy, 0.85, h, tiny[在用])
      blk(draw, x + 0.85, dy, 1.85, h, tiny($n + m_2$), alloc: false, new: true)
    } else if after == 3 {
      blk(draw, x, dy, 1.85, h, tiny($m_1 + n$), alloc: false, new: true)
      blk(draw, x + 1.85, dy, 0.85, h, tiny[在用])
    } else {
      blk(draw, x, dy, 2.7, h, tiny($m_1 + n + m_2$), alloc: false, new: true)
    }
  }
  cell(0, 1.9, [情形 1：前后都在用，只把自己标成空闲], false, false, 1)
  cell(6.6, 1.9, [情形 2：后块空闲，并掉后块], false, true, 2)
  cell(0, 0, [情形 3：前块空闲，并进前块], true, false, 3)
  cell(6.6, 0, [情形 4：两边都空闲，三块并成一块], true, true, 4)
  content((6.0, 3.85), anchor: "north",
    tiny[深色的两格是头部和脚部；前块的大小从紧挨着当前头部的那个脚部读出来])
})
