// 第 3 步：一个描述符表把四类完全不同的对象收到同一组读写接口下面。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 用户程序
  unit(draw, (0, 2.6), (2.9, 4.4), align(center, small[进程\ 只会 `read` 和 `write`\ 一个整数描述符]))
  // 描述符表
  rect((3.6, 1.6), (6.0, 5.1), radius: 0.1, stroke: 1pt + accent, fill: accent.lighten(94%))
  content((4.8, 4.88), small(text(fill: accent)[每个进程一张描述符表]))
  let fds = ("0 标准输入", "1 标准输出", "3 文件", "4 管道", "5 套接字", "6 终端")
  for (k, f) in fds.enumerate() {
    let y = 4.25 - k * 0.44
    rect((3.8, y), (5.8, y + 0.38), radius: 0.04, stroke: 0.6pt + accent, fill: white)
    content((3.95, y + 0.19), anchor: "west", small(f))
  }
  line((2.9, 3.5), (3.6, 3.5), stroke: 0.9pt + accent, mark: arrow(accent))

  // 四类对象
  let objs = (
    ("磁盘上的文件", [读写位置可以用 `lseek` 挪动]),
    ("进程间的管道", [读端等着写端，`lseek` 一定失败]),
    ("本机套接字", [两端对等，还能跨机器]),
    ("终端与设备文件", [字节来自键盘、去往屏幕或设备寄存器]),
  )
  for (k, (nm, note)) in objs.enumerate() {
    let y = 4.3 - k * 0.95
    rect((7.4, y), (9.9, y + 0.72), radius: 0.06, stroke: 0.8pt + ink, fill: grey)
    content((8.65, y + 0.36), small(nm))
    line((6.0, 3.4), (7.4, y + 0.36), stroke: 0.7pt + accent, mark: arrow(accent))
    content((10.1, y + 0.36), anchor: "west", box(width: 4.1cm, small(note)))
  }
  content((0, 1.3), anchor: "west",
    small[同一段 `write` 加 `read` 的代码在四类对象上都把那五个字节原样取了回来。])
  content((0, 0.8), anchor: "west",
    small[抽象也有缝，`lseek` 只在有位置的对象上成立，在管道上返回 $-1$ 并把 `errno` 置成 29。])
})
