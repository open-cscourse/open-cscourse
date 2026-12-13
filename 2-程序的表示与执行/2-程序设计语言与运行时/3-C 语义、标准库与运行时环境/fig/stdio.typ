// 第 2 步：标准库在描述符上加的那一层缓冲。蓝色是这一步新加入的部分。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  unit(draw, (0, 3.9), (2.5, 5.3), align(center, small[用户代码\ `printf`\ `putchar`]))
  // FILE 结构
  rect((3.1, 3.5), (9.3, 5.75), radius: 0.1, stroke: 1pt + accent, fill: accent.lighten(94%))
  content((6.2, 5.57), small(text(fill: accent)[`FILE`：一个描述符加一块缓冲区]))
  content((3.3, 4.95), anchor: "west", small(text(fill: accent)[`_fileno = 1`　模式位　出错与文件末尾标志]))
  let bx = 3.4
  let bw = 5.7
  rect((bx, 3.8), (bx + bw, 4.45), stroke: 0.8pt + accent, fill: white)
  rect((bx, 3.8), (bx + bw * 0.42, 4.45), stroke: none, fill: accent.lighten(70%))
  content((bx + bw * 0.21, 4.125), small[已写入])
  content((bx + bw * 0.71, 4.125), small[空闲])
  content((bx, 3.72), anchor: "north-west", small(mono("_IO_buf_base")))
  content((bx + bw * 0.42, 4.5), anchor: "south", small(mono("_IO_write_ptr")))
  content((bx + bw, 3.72), anchor: "north-east", small(mono("_IO_buf_end")))
  line((2.5, 4.6), (3.1, 4.6), stroke: 0.9pt + accent, mark: arrow(accent))

  unit(draw, (10.4, 3.9), (12.9, 5.3), align(center, small[操作系统内核]))
  line((9.3, 4.6), (10.4, 4.6), stroke: 0.9pt + ink, mark: arrow(ink))
  content((9.85, 4.7), anchor: "south", small(mono("write")))

  // 三种模式
  let head = ("缓冲模式", "什么时候真的发出 write", "库默认用在哪里", "整行写", "逐字符写")
  content((11.8, 3.6), small(text(fill: accent)[实测 10 行 140 字节产生几次 `write`]))
  let rows = (
    ("全缓冲", "缓冲区满、fflush、exit", "重定向到文件或管道的标准输出", "1", "1"),
    ("行缓冲", "以上，再加遇到换行", "连着终端的标准输出", "10", "10"),
    ("无缓冲", "每次调用都写", "标准错误", "10", "140"),
  )
  let cols = (0.0, 1.5, 5.6, 10.6, 11.8, 12.9)
  for (k, h) in head.enumerate() {
    content(((cols.at(k) + cols.at(k + 1)) / 2, 3.12), small(h))
  }
  for (r, row) in rows.enumerate() {
    let y = 2.55 - r * 0.52
    for (k, cell) in row.enumerate() {
      let hit = k >= 3
      rect((cols.at(k) + 0.05, y), (cols.at(k + 1) - 0.05, y + 0.42), radius: 0.05,
        stroke: 0.6pt + (if hit { accent } else { ink }),
        fill: if hit { accent.lighten(90%) } else { grey })
      content(((cols.at(k) + cols.at(k + 1)) / 2, y + 0.21),
        small(text(fill: if hit { accent } else { ink }, cell)))
    }
  }
})
