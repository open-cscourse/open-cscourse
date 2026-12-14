// 第 0 步：一个全局批次切成几份，每个进程拿一份、各自算各自的梯度，再用一次全归约把梯度
// 加起来除以全局批量。蓝色是这一步新加进来的那一次全归约。数据取自 ../code/d0.c。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let x0 = 0.0
  // 上方：一个批次被切成四段
  for s in range(4) {
    unit(draw, (x0 + s * 1.5, 2.5), (x0 + s * 1.5 + 1.3, 2.9), tiny[样本 #(s * 16)–#(s * 16 + 15)])
  }
  content((x0 - 0.15, 2.7), anchor: "east", small[全局批次 64])
  // 中间：四个进程各有一份完整的模型副本
  for s in range(4) {
    unit(draw, (x0 + s * 1.5, 1.2), (x0 + s * 1.5 + 1.3, 2.1),
      tiny[进程 #s\ 模型副本\ 105.7 万参数])
    line((x0 + s * 1.5 + 0.65, 2.5), (x0 + s * 1.5 + 0.65, 2.1), mark: arrow(ink), stroke: 0.8pt + ink)
    content((x0 + s * 1.5 + 0.72, 0.98), anchor: "west", tiny[$g_#s$])
  }
  // 下方：全归约
  unit(draw, (x0 + 0.6, 0.2), (x0 + 5.2, 0.75),
    tiny[全归约求和，再除以全局批次 64], new: true, w: 1.2pt)
  for s in range(4) {
    line((x0 + s * 1.5 + 0.65, 1.2), (x0 + s * 1.5 + 0.65, 0.75),
      mark: arrow(accent), stroke: 1pt + accent)
  }
  for s in range(4) {
    line((x0 + s * 1.5 + 0.9, 0.2), (x0 + s * 1.5 + 0.9, -0.25), mark: arrow(accent),
      stroke: 1pt + accent)
    unit(draw, (x0 + s * 1.5 + 0.25, -0.75), (x0 + s * 1.5 + 1.55, -0.25),
      tiny[各自更新\ 参数仍然相同], new: true)
  }
  content((-0.7, -1.05), anchor: "north-west", note(13.4cm)[每个进程持有一份完整的模型副本，只是喂进去的样本不同；一步末尾的那次全归约把 $N$ 份梯度逐元素加起来，于是每个进程拿到的都是整个全局批次的梯度之和。四个进程更新之后参数逐位相同，`d1.c` 在 2、4、8 个进程下都核对过。这一步要搬的字节数只由参数量决定，与批次大小无关。])
})
