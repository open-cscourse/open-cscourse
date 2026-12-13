// 第 4 步：一次切换的代价阶梯，横轴是对数刻度的周期数。每一级新加的那样东西用蓝色标出，
// 数字全部由 ../code/t1.c 与 t4.c 在本机测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let x0 = 0.0
  let sc(c) = x0 + (calc.log(c) / calc.log(10.0)) * 2.35   // 每十倍 2.35 厘米
  // 刻度
  for c in (10, 100, 1000, 10000) {
    line((sc(c), 0.25), (sc(c), 3.5), stroke: (paint: luma(205), thickness: 0.5pt, dash: "dashed"))
    content((sc(c), 0.1), anchor: "north", small(str(c)))
  }
  content((sc(1000), -0.3), anchor: "north", small[周期数（对数刻度）])
  let bar(y, c, nm, note, new: false) = {
    rect((x0 + 0.05, y), (sc(c), y + 0.46), radius: 0.06,
      stroke: 0.8pt + if new { accent } else { ink },
      fill: if new { accent.lighten(70%) } else { grey })
    content((sc(c) + 0.12, y + 0.23), anchor: "west", small[#c　#nm])
    content((x0 + 0.15, y + 0.23), anchor: "west", text(size: 5.5pt, fill: ink, note))
  }
  bar(2.95, 12, [手写的一次换栈], [56 字节])
  bar(2.35, 156, [再存取一次浮点与向量现场], [832 字节], new: true)
  bar(1.75, 2168, [`swapcontext` 多一次改信号掩码的系统调用], [], new: true)
  bar(1.15, 7358, [同一进程里两条内核线程经管道往返], [], new: true)
  bar(0.55, 8345, [换成两个进程，多一次换页表], [], new: true)
})
