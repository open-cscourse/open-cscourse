// 第 4 步：longjmp 把栈帧列表截回标记处，但只恢复寄存器，不恢复内存。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 栈帧列表
  let frames = ("main", "parse_pair", "parse_digits")
  for (k, f) in frames.enumerate() {
    let y = 4.2 - k * 0.72
    rect((0.6, y), (3.6, y + 0.6), radius: 0.06, stroke: 0.8pt + ink, fill: grey)
    content((2.1, y + 0.3), small(f))
    if k > 0 {
      line((0.45, y + 0.9), (0.45, y + 0.3), (0.6, y + 0.3), stroke: 0.7pt + ink,
        mark: arrow(ink))
    }
  }
  content((2.1, 4.95), small[调用栈，越往下越深])
  // setjmp 留下的标记
  line((3.6, 4.5), (4.5, 4.5), stroke: 0.9pt + accent, mark: arrow(accent))
  content((4.6, 4.5), anchor: "west", box(width: 8.6cm,
    small(text(fill: accent)[`setjmp(env)` 在这里留下标记：`sp`、返回地址和全部被调用者保存寄存器])))
  // longjmp 跳回
  line((3.6, 3.06), (4.2, 3.06), (4.2, 4.2), (3.6, 4.2),
    stroke: 0.9pt + warn, mark: arrow(warn))
  content((4.6, 3.06), anchor: "west", box(width: 8.6cm,
    small(text(fill: warn)[`longjmp(env, 2)` 直接回到标记处，中间两层的栈帧就此作废，它们申请的内存、打开的文件、持有的锁都不会释放])))

  // 跳回之后四个变量的实测值
  content((0, 2.52), anchor: "west", small[跳回之后，`main` 里四个局部变量的实测值])
  let head = ("变量", "存储期与限定", "-O0", "-O1 与 -O2", "可不可信")
  let rows = (
    ("plain", "自动、非 volatile、跳走前改过", "1", "0", false),
    ("kept", "自动、volatile、跳走前改过", "1", "1", true),
    ("persistent", "静态存储期", "1", "1", true),
    ("untouched", "自动、非 volatile、跳走前没改过", "7", "7", true),
  )
  let cols = (0.0, 1.9, 7.3, 8.5, 10.4, 13.4)
  for (k, h) in head.enumerate() {
    content(((cols.at(k) + cols.at(k + 1)) / 2, 2.12), small(h))
  }
  for (r, (name, kind, a, b, good)) in rows.enumerate() {
    let y = 1.58 - r * 0.46
    let cells = (name, kind, a, b, if good { "可信" } else { "不可信" })
    for (k, cell) in cells.enumerate() {
      let c = if k == 4 or k == 3 { if good { accent } else { warn } } else { ink }
      rect((cols.at(k) + 0.05, y), (cols.at(k + 1) - 0.05, y + 0.38), radius: 0.04,
        stroke: 0.6pt + c,
        fill: if k == 4 or k == 3 { c.lighten(90%) } else { grey })
      content(((cols.at(k) + cols.at(k + 1)) / 2, y + 0.19), small(text(fill: c, cell)))
    }
  }
})
