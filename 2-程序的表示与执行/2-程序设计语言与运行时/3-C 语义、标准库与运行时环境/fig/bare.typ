// 第 0 步：不链接标准库的程序。蓝色是程序自己带的全部代码。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 可执行文件
  rect((0, 2.3), (4.2, 4.6), radius: 0.1, stroke: 1pt + accent, fill: accent.lighten(94%))
  content((2.1, 4.4), small(text(fill: accent)[s0，整个文件 9200 字节]))
  unit(draw, (0.25, 3.5), (3.95, 4.05), [`.text` 共 165 字节], new: true)
  unit(draw, (0.25, 2.5), (1.9, 3.1), mono("_start"), new: true)
  unit(draw, (2.3, 2.5), (3.95, 3.1), mono("start_c"), new: true)
  line((1.9, 2.8), (2.3, 2.8), stroke: 0.8pt + accent, mark: arrow(accent))

  // 内核
  unit(draw, (8.8, 2.3), (11.6, 4.6), [操作系统内核])
  line((8.8, 4.2), (4.2, 4.2), stroke: 0.9pt + ink, mark: arrow(ink))
  content((6.5, 4.3), anchor: "south", small[`execve` 设好 PC])
  line((4.2, 3.3), (8.8, 3.3), stroke: 0.9pt + accent, mark: arrow(accent))
  content((6.5, 3.4), anchor: "south", small(text(fill: accent)[`write(1, msg, 31)`]))
  line((4.2, 2.6), (8.8, 2.6), stroke: 0.9pt + accent, mark: arrow(accent))
  content((6.5, 2.7), anchor: "south", small(text(fill: accent)[`exit(0)`]))

  // 三个版本的正文段大小
  content((0, 1.75), anchor: "west", small[同一句话，三种链接方式，正文段的字节数])
  let rows = (
    ("不链接标准库", "165", true),
    ("动态链接 libc", "1328，运行时还要装入 1.9 MB 的 libc.so.6 和动态链接器", false),
    ("静态链接 libc", "641227", false),
  )
  for (k, (name, n, hit)) in rows.enumerate() {
    let y = 1.0 - k * 0.52
    content((0.1, y + 0.21), anchor: "west", small(name))
    rect((2.6, y), (11.6, y + 0.42), radius: 0.05,
      stroke: 0.6pt + (if hit { accent } else { ink }),
      fill: if hit { accent.lighten(90%) } else { grey })
    content((2.75, y + 0.21), anchor: "west", small(text(fill: if hit { accent } else { ink }, n)))
  }
})
