// 第 5 步：对象缓存。一片内存按同一种对象的大小切开，分配与释放只是摘下或挂回一个对象。
// 三个缓存的字段取自本机 /proc/slabinfo，由 ../code/m5.c 读出来。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 一片 4 KiB 的内存切成 21 个 192 字节的对象
  let W = 8.0
  let n = 21
  for k in range(0, n) {
    let w = W * 192 / 4096
    let used = k < 13
    rect((k * w, 1.4), ((k + 1) * w - 0.02, 1.95),
      stroke: 0.6pt + (if used { ink } else { accent }),
      fill: if used { grey } else { accent.lighten(80%) })
  }
  rect((n * W * 192 / 4096, 1.4), (W, 1.95), stroke: 0.6pt + warn, fill: warn.lighten(90%))
  content((0, 2.05), anchor: "south-west",
    small[一片 dentry 缓存：4096 字节切成 21 个 192 字节的对象，灰色在用，蓝色空闲])
  content((W + 0.1, 1.67), anchor: "west", tiny(text(fill: warn)[余 64 字节]))
  line((n * W * 192 / 4096, 1.3), (W, 1.3), stroke: 0.6pt + warn, mark: both(warn))
  // 伙伴系统与对象缓存的分工
  unit(draw, (0, 0.1), (2.9, 0.75), tiny[伙伴系统，按 2 的幂给整页])
  unit(draw, (3.4, 0.1), (6.6, 0.75), tiny[对象缓存，一片切成等大的对象], new: true)
  unit(draw, (7.1, 0.1), (10.3, 0.75), tiny[kmalloc 与 kmem_cache_alloc])
  line((2.9, 0.42), (3.4, 0.42), stroke: 0.7pt + accent, mark: arrow(accent))
  line((6.6, 0.42), (7.1, 0.42), stroke: 0.7pt + accent, mark: arrow(accent))
  content((0, -0.1), anchor: "north-west", small[一种大小的对象只在自己的缓存里取用，从不分割也不合并。])
})
