// 1.2.2 标准输入、标准输出与标准错误三路文件描述符重定向分流架构
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  unit(draw, (0.0, 1.7), (4.4, 4.7),
    align(center)[*标准输入源*\
      #v(2pt)
      #tiny[默认读取伪终端键盘] \
      #tiny[或 `< in.txt` 文件输入]],
    new: false)

  unit(draw, (5.7, 1.2), (11.6, 5.2),
    align(center)[*用户态进程文件描述符表*\
      #v(3pt)
      #tiny[0 号 `stdin` 标准输入端] \
      #tiny[1 号 `stdout` 结构化数据流] \
      #tiny[2 号 `stderr` 诊断与告警流]],
    new: true, w: 0.9pt)

  line((4.4, 3.2), (5.7, 3.2), stroke: 0.85pt + accent, mark: arrow(accent))
  content((5.05, 3.62), anchor: "center", tiny[`fd 0`])

  unit(draw, (12.9, 3.4), (17.6, 5.2),
    align(center)[*结果文件或下游管道*\
      #tiny[`> out.csv` 干净业务载荷]],
    bg: okc.lighten(90%), c: okc)

  unit(draw, (12.9, 1.2), (17.6, 3.0),
    align(center)[*终端屏幕或错误日志*\
      #tiny[`2> err.log` 独立排错记录]],
    bg: bad.lighten(92%), c: bad)

  line((11.6, 4.3), (12.9, 4.3), stroke: 0.85pt + okc, mark: arrow(okc))
  content((12.25, 4.72), anchor: "center", tiny(text(fill: okc)[`fd 1`]))

  line((11.6, 2.1), (12.9, 2.1), stroke: 0.85pt + bad, mark: arrow(bad))
  content((12.25, 2.52), anchor: "center", tiny(text(fill: bad)[`fd 2`]))

  unit(draw, (0.0, 0.0), (17.6, 0.85),
    align(center)[#tiny[数据流与诊断流物理分离，防止进度提示与偶发告警混入标准输出破坏下游解析器]],
    bg: grey, c: ink.lighten(30%), w: 0.65pt)
})
