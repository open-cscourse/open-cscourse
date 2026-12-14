// 一次算子调用要走两次分派。第一次按算子与设备查表，第二次按数据类型选实现。
// 蓝色是接入一台新设备时要填的那一列，以及它自带的缓冲区池。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 调用点
  unit(draw, (0, 2.9), (3.2, 3.5), tiny[`t_call(OP_ADD, a, b, c)`])
  content((1.6, 2.8), anchor: "north", tiny[输出张量携带设备与数据类型元数据])

  // 第一次分派：算子乘设备的表
  let x0 = 4.2
  let cw = 1.35
  let rh = 0.5
  content((x0, 4.1), anchor: "west", small[第一次分派，按算子与设备查表])
  unit(draw, (x0 + cw, 3.3), (x0 + 2 * cw, 3.8), small[CPU])
  unit(draw, (x0 + 2 * cw, 3.3), (x0 + 3 * cw, 3.8), small[ACC], new: true)
  let rows = (("OP_ADD", "cpu_add", "acc_add"), ("OP_MUL", "cpu_mul", "acc_mul"))
  for (i, r) in rows.enumerate() {
    unit(draw, (x0, 3.3 - (i + 1) * rh), (x0 + cw, 3.3 - i * rh), tiny(raw(r.at(0))))
    for j in (0, 1) {
      unit(draw, (x0 + (j + 1) * cw, 3.3 - (i + 1) * rh), (x0 + (j + 2) * cw, 3.3 - i * rh),
        tiny(raw(r.at(j + 1))), bg: if j == 1 { accent.lighten(85%) } else { white },
        c: if j == 1 { accent } else { ink }, w: 0.7pt)
    }
  }
  line((3.2, 3.2), (x0 + 2.5 * cw, 3.2), (x0 + 2.5 * cw, 2.85),
    stroke: 0.9pt + ink, mark: arrow(ink))
  content((x0 + 3 * cw + 0.2, 2.5), anchor: "west", tiny(text(fill: accent)[
    接入新设备时，\ 补充该列实现]))

  // 第二次分派：按数据类型
  unit(draw, (x0 + 1.1 * cw, 1.45), (x0 + 2.9 * cw, 2.05), tiny[`switch (c->dtype)`])
  line((x0 + 2.5 * cw, 2.3), (x0 + 2.5 * cw, 2.1), stroke: 0.9pt + ink, mark: arrow(ink))
  content((x0 + 1.05 * cw, 1.75), anchor: "east", tiny[第二次分派，\ 按数据类型])
  unit(draw, (x0 + 1.1 * cw, 0.5), (x0 + 1.9 * cw, 1.05), tiny[`add_f32`])
  unit(draw, (x0 + 2.1 * cw, 0.5), (x0 + 2.9 * cw, 1.05), tiny[`add_i32`])
  line((x0 + 1.7 * cw, 1.45), (x0 + 1.5 * cw, 1.05), stroke: 0.7pt + ink, mark: arrow(ink))
  line((x0 + 2.3 * cw, 1.45), (x0 + 2.5 * cw, 1.05), stroke: 0.7pt + ink, mark: arrow(ink))

  // 缓冲区池
  unit(draw, (0, 1.2), (3.2, 2.1), align(center)[缓冲区池\ #tiny[每个设备一条空闲块链表]],
    new: true)
  content((1.6, 1.1), anchor: "north", tiny[创建张量时向对应设备内存池申请，\ 释放后归还池中复用])
  line((1.6, 2.9), (1.6, 2.15), stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"),
    mark: arrow(accent))
})
