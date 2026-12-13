// 第 5 步：命令行参数到了程序手里是什么样子，以及 getopt 处理完之后 optind 停在哪里。
// 下面这一行命令的 argc 与 optind 由 ../code/w5.c 打印出来。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 4.3), anchor: "west",
    small[在 shell 里敲 #mono("./w5 -n 3 the of")，引号和通配符由 shell 先处理掉，
      程序拿到的已经是切好的字符串])
  let cw = 1.3
  let x0 = 1.9
  for k in range(6) {
    let hit = k >= 3 and k < 5
    rect((x0 + k * cw, 2.9), (x0 + (k + 1) * cw, 3.4), stroke: 0.7pt + ink,
      fill: if hit { accent.lighten(88%) } else { grey })
    content((x0 + (k + 0.5) * cw, 3.5), anchor: "south", small[#mono("argv[" + str(k) + "]")])
  }
  content((x0 + 5.5 * cw, 3.15), mono("NULL"))
  content((x0 - 0.15, 3.15), anchor: "east", small[#mono("char **argv")])
  // 各自指向的字符串
  for (k, s) in ("./w5", "-n", "3", "the", "of").enumerate() {
    let hit = k >= 3
    rect((x0 + k * cw + 0.15, 1.9), (x0 + (k + 1) * cw - 0.15, 2.4),
      stroke: (if hit { 1pt + accent } else { 0.7pt + ink }),
      fill: if hit { accent.lighten(88%) } else { grey })
    content((x0 + (k + 0.5) * cw, 2.15), mono(s + "\\0"))
    line((x0 + (k + 0.5) * cw, 2.9), (x0 + (k + 0.5) * cw, 2.45), stroke: 0.6pt + ink,
      mark: arrow(ink))
  }
  content((x0 - 0.15, 2.15), anchor: "east", small[各自是一段\ 以零结尾的字节])
  content((x0 + 5.5 * cw, 2.15), anchor: "north",
    small[标准要求\ #mono("argv[argc]")\ 是空指针])

  // argc 与 optind
  line((x0, 1.6), (x0 + 5 * cw, 1.6), stroke: 0.7pt + ink, mark: both(ink))
  content((x0 + 2.5 * cw, 1.5), anchor: "north", small[#mono("argc") 是 5，程序名算第一个])
  line((x0 + 3 * cw, 4.0), (x0 + 3 * cw, 3.5), stroke: 1pt + accent, mark: arrow(accent))
  content((x0 + 3 * cw + 0.1, 4.05), anchor: "west",
    small(text(fill: accent)[#mono("getopt") 处理完选项后 #mono("optind") 停在这里，往后都是普通参数]))

  content((0, 1.0), anchor: "north-west", small[
    #mono("getopt(argc, argv, \"hln:m:v\")") 每调一次返回一个选项字母，
    字母后面的冒号表示它要带参数，参数的地址放进 #mono("optarg")；\
    所以 #mono("-n 3") 与 #mono("-n3") 是同一回事，而 #mono("-v -n 3") 与 #mono("-vn3") 也是同一回事。])
})
