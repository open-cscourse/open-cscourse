// 1.2.2 终端模拟器、伪终端内核设备与 Shell 解释器进程的交互边界
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  unit(draw, (0.0, 1.0), (4.5, 4.8),
    align(center)[*用户态终端模拟器*\
      #v(3pt)
      #tiny[捕获键盘物理按键] \
      #tiny[解析色彩与光标序列] \
      #tiny[渲染屏幕字符网格]],
    new: false)

  rect((5.8, 0.4), (11.8, 5.4), radius: 0.14, fill: grey, stroke: 0.8pt + accent)
  content((8.8, 4.95), anchor: "center", small(text(fill: accent)[*Linux 内核伪终端子系统*]))

  unit(draw, (6.1, 2.9), (11.5, 4.4),
    align(center)[*PTY 主端与行规程*\
      #tiny[行编辑缓冲与字符回显] \
      #tiny[`Ctrl-C` 转 `SIGINT` 信号]],
    new: true)

  unit(draw, (6.1, 0.8), (11.5, 2.3),
    align(center)[*PTY 从端设备文件*\
      #tiny[`/dev/pts/0` 字节流接口]],
    bg: white, c: accent)

  line((8.8, 2.9), (8.8, 2.3), stroke: 0.8pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.65))

  unit(draw, (13.1, 1.0), (17.6, 4.8),
    align(center)[*用户态 Shell 进程*\
      #v(3pt)
      #tiny[从从端读入命令文本] \
      #tiny[展开环境变量与路径] \
      #tiny[系统调用创建子进程]],
    bg: okc.lighten(90%), c: okc)

  line((4.5, 3.6), (5.8, 3.6), stroke: 0.85pt + accent, mark: arrow(accent))
  content((5.15, 4.05), anchor: "center", tiny[按键流])

  line((5.8, 2.1), (4.5, 2.1), stroke: 0.85pt + ink, mark: arrow(ink))
  content((5.15, 1.65), anchor: "center", tiny[回显流])

  line((11.8, 3.6), (13.1, 3.6), stroke: 0.85pt + accent, mark: arrow(accent))
  content((12.45, 4.05), anchor: "center", tiny[`fd 0`])

  line((13.1, 2.1), (11.8, 2.1), stroke: 0.85pt + okc, mark: arrow(okc))
  content((12.45, 1.65), anchor: "center", tiny[`fd 1/2`])
})
