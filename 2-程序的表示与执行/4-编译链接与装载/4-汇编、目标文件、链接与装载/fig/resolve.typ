// 符号解析：链接器按命令行次序扫过每个文件，维护已定义集合 D 与未解析集合 U。
// 静态库只在扫到它的那一刻按 U 里的名字取成员，所以把库放在前面就什么也取不出来。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((5.4, 4.3), anchor: "south", [链接器按命令行从左到右只扫一趟])

  content((-0.1, 3.7), anchor: "west", small[库放在后面])
  unit(draw, (2.2, 3.4), (4.1, 4.0), small[`call_scale.o`], new: true)
  unit(draw, (4.7, 3.4), (6.3, 4.0), small[`libvec.a`], new: true)
  content((6.9, 3.7), anchor: "west", small[D = {`main`}])
  content((8.9, 3.7), anchor: "west", small[U = { }])
  content((0.0, 2.6), anchor: "west",
    small(text(fill: accent)[扫到归档文件时 U 里还有 `scale`，于是把 `vec.o` 取出来参加链接，链接成功]))

  content((-0.1, 1.4), anchor: "west", small[库放在前面])
  unit(draw, (2.2, 1.1), (3.8, 1.7), small[`libvec.a`])
  unit(draw, (4.4, 1.1), (6.3, 1.7), small[`call_scale.o`], new: true)
  content((6.9, 1.4), anchor: "west", small[D = {`main`}])
  content((8.9, 1.4), anchor: "west", small[U = {`scale`}])
  content((0.0, 0.35), anchor: "west",
    small(text(fill: warn)[扫到归档文件时 U 还是空的，一个成员也不取；扫完才发现 `scale` 没有着落，\ 可是库已经过去了，于是报 undefined reference to \`scale\']))
})
