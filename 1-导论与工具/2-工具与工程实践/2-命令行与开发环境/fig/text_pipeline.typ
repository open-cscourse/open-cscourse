// 1.2.2 文本流过滤检索与结构化字段抽取单行分析管道
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  unit(draw, (0.0, 1.4), (3.0, 4.1),
    align(center)[*行过滤进程*\
      #v(2pt)
      #tiny[`grep "ERROR"`] \
      #tiny[筛选故障记录]],
    new: true)

  unit(draw, (3.6, 1.4), (6.7, 4.1),
    align(center)[*内核管道缓冲*\
      #v(2pt)
      #tiny[64 KiB 环形队列] \
      #tiny[满阻塞空挂起]],
    bg: grey, c: ink)

  unit(draw, (7.3, 1.4), (10.3, 4.1),
    align(center)[*字段抽取进程*\
      #v(2pt)
      #tiny[`cut -d' ' -f3`] \
      #tiny[切分源地址列]],
    new: true)

  unit(draw, (10.9, 1.4), (14.0, 4.1),
    align(center)[*内核管道缓冲*\
      #v(2pt)
      #tiny[字节流边产边消] \
      #tiny[零临时文件落盘]],
    bg: grey, c: ink)

  unit(draw, (14.6, 1.4), (17.6, 4.1),
    align(center)[*归并计数进程*\
      #v(2pt)
      #tiny[`sort | uniq -c`] \
      #tiny[输出频次排序]],
    bg: okc.lighten(90%), c: okc)

  line((3.0, 2.75), (3.6, 2.75), stroke: 0.85pt + accent, mark: arrow(accent))
  line((6.7, 2.75), (7.3, 2.75), stroke: 0.85pt + accent, mark: arrow(accent))
  line((10.3, 2.75), (10.9, 2.75), stroke: 0.85pt + accent, mark: arrow(accent))
  line((14.0, 2.75), (14.6, 2.75), stroke: 0.85pt + okc, mark: arrow(okc))

  unit(draw, (0.0, 0.1), (17.6, 1.0),
    align(center)[#tiny[内核流控背压驱动各单一职责进程多核并发推进，处理数十 GiB 日志全程保持常数级内存]],
    bg: accent.lighten(92%), c: accent, w: 0.7pt)
})
