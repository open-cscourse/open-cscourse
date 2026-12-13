// 第 0 步的机器：内核与“应用”在同一个映像里、同一个特权级上。
// 红色是应用随手做成的四件事，它们一件也没有被挡住。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 4.5), anchor: "south-west", small[一个映像，一个特权级（机器模式）])
  rect((0, 0.3), (4.4, 4.4), radius: 0.1, stroke: 1pt + ink, fill: white)
  content((2.2, 4.1), small[映像 0x80000000 起])
  unit(draw, (0.3, 3.0), (4.1, 3.7), small[`kmain`：打印账本，调用应用])
  unit(draw, (0.3, 2.0), (4.1, 2.7), small[`app`：一个普通的 C 函数], bad: true)
  unit(draw, (0.3, 1.0), (4.1, 1.7), small[`ktab`：内核自己的账本])
  content((2.2, 0.65), small[两者之间只隔着一条 `call`])

  let hit(y, a, b) = {
    line((4.4, y), (6.1, y), stroke: 1pt + warn, mark: arrow(warn))
    content((5.25, y + 0.14), small(text(fill: warn, a)))
    unit(draw, (6.1, y - 0.35), (10.9, y + 0.35), small(b), bad: true)
  }
  hit(3.9, [`sd`], [把 `ktab.uid` 改成 0、权限开到全满])
  hit(2.9, [`sb`], [绕过内核直接写串口 0x10000000])
  hit(1.9, [`sd`], [把内核的服务次数抹成零])
  hit(0.9, [`sw`], [写复位设备 0x100000，整台机器关掉])
  content((8.5, 0.3), small[四件事全部得手])
})
