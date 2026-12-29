// 1.2.2 进程创建执行流、环境变量继承遮蔽与退出状态码短路熔断
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  unit(draw, (0.0, 3.3), (5.1, 5.4),
    align(center)[*父进程 Shell*\
      #tiny[`PATH` 前置虚拟目录] \
      #tiny[继承环境变量副本]],
    new: false)

  unit(draw, (6.3, 3.3), (11.3, 5.4),
    align(center)[*路径遮蔽检索*\
      #tiny[按序匹配同名命令] \
      #tiny[命中首个 `x` 位文件]],
    new: true)

  unit(draw, (12.5, 3.3), (17.6, 5.4),
    align(center)[*程序执行与退出*\
      #tiny[替换子进程地址空间] \
      #tiny[0 成功，非 0 报异常]],
    bg: okc.lighten(90%), c: okc)

  line((5.1, 4.35), (6.3, 4.35), stroke: 0.85pt + accent, mark: arrow(accent))
  content((5.7, 4.78), anchor: "center", tiny[`fork`])

  line((11.3, 4.35), (12.5, 4.35), stroke: 0.85pt + okc, mark: arrow(okc))
  content((11.9, 4.78), anchor: "center", tiny[`execve`])

  unit(draw, (0.0, 0.4), (5.1, 2.5),
    align(center)[*脚本潜在异常*\
      #tiny[拼错未赋值变量名] \
      #tiny[或管道上游崩溃退出]],
    bg: bad.lighten(92%), c: bad)

  unit(draw, (6.3, 0.4), (11.3, 2.5),
    align(center)[*防御闸门 `set -euo pipefail`*\
      #tiny[`-u` 拒空串，双引号防分词] \
      #tiny[`pipefail` 捕获上游非零码]],
    new: true, w: 0.9pt)

  unit(draw, (12.5, 0.4), (17.6, 2.5),
    align(center)[*短路熔断停机*\
      #tiny[`-e` 当场中止危险步骤] \
      #tiny[阻断脏数据向下游扩散]],
    bg: okc.lighten(90%), c: okc)

  line((5.1, 1.45), (6.3, 1.45), stroke: 0.85pt + bad, mark: arrow(bad))
  content((5.7, 1.88), anchor: "center", tiny[故障])

  line((11.3, 1.45), (12.5, 1.45), stroke: 0.85pt + accent, mark: arrow(accent))
  content((11.9, 1.88), anchor: "center", tiny[熔断])
})
