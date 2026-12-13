// 三个目标文件的同名节被拼到一起，每个节定下地址，每个符号跟着它所在的节走。
// 所有地址都是 ../code/build/mylink 实际算出来的，与 ld 给出的逐个相同。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ab = arrow(accent)
  let obj(x, name, t, d) = {
    content((x + 0.9, 5.25), anchor: "south", small[#name])
    unit(draw, (x, 4.5), (x + 1.8, 5.05), small[`.text` #t])
    unit(draw, (x, 3.8), (x + 1.8, 4.35), small[`.data` #d])
  }
  obj(0.0, `boot.o`, [0x6f], [0])
  obj(2.1, `app.o`, [0x19], [8])
  obj(4.2, `vec.o`, [0xa], [4])
  content((3.0, 3.6), anchor: "north", small[节的地址都还是 0，符号的值是节内偏移])
  line((6.3, 4.4), (6.9, 4.4), stroke: 1.2pt + accent, mark: ab)

  // 合并后的映像
  content((10.3, 6.3), anchor: "south", small[合并后的可执行文件])
  for (x, w, lab) in ((7.2, 3.0, [`boot.o` 的 `.text`]), (10.2, 1.5, [`app.o` 的 `.text`]),
                      (11.7, 1.4, [`vec.o` 的 `.text`])) {
    unit(draw, (x, 4.5), (x + w, 5.05), small[#lab], new: true)
  }
  for (x, w, lab) in ((7.2, 2.2, [`app.o` 的 `.data`]), (9.4, 1.4, [`vec.o` 的 `.data`]),
                      (10.8, 1.6, [`app.o` 的 `.bss`])) {
    unit(draw, (x, 3.8), (x + w, 4.35), small[#lab], new: true)
  }
  for (x, y, lab) in ((7.2, 5.3, `_start` + " 0x401000"), (10.2, 5.75, `run` + " 0x40106f"),
                      (11.7, 5.3, `scale` + " 0x401088")) {
    line((x, 4.5), (x, y), stroke: 0.8pt + accent)
    content((x, y + 0.05), anchor: "south-west", small(text(fill: accent)[#lab]))
  }
  for (x, y, lab) in ((7.2, 3.35, `pfactor` + " 0x402000"), (9.4, 2.9, `factor` + " 0x402008"),
                      (10.8, 3.35, `result` + " 0x40200c")) {
    line((x, 3.8), (x, y), stroke: 0.8pt + accent)
    content((x, y - 0.05), anchor: "north-west", small(text(fill: accent)[#lab]))
  }
})
