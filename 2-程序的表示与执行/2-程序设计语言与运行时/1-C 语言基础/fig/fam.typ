// 第 3 步：键与表项分开两次分配，还是用柔性数组成员一次分配出来。
// 下面的两组数由 ../code/w3.c 在同一份语料的 22 个不同的键上测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 0.26
  let x0 = 2.3
  // 画一段按字节计长的字段
  let field(x, y, n, name, c) = {
    rect((x, y), (x + n * bw, y + 0.5), stroke: 0.8pt + c,
      fill: if c == warn { warn.lighten(90%) } else if c == accent { accent.lighten(88%) } else { grey })
    content((x + n * bw / 2, y + 0.25), small(text(fill: c, name)))
  }
  // 对照组：两次分配
  content((0, 3.75), anchor: "west", small[键另外\ 分配一块])
  field(x0, 3.5, 4, [#mono("hash")], ink)
  field(x0 + 4 * bw, 3.5, 4, [#mono("count")], ink)
  field(x0 + 8 * bw, 3.5, 2, [#mono("len")], ink)
  field(x0 + 10 * bw, 3.5, 6, [填充], warn)
  field(x0 + 16 * bw, 3.5, 8, [#mono("char *key")], ink)
  content((x0, 4.25), anchor: "west", small[#mono("sizeof") 是 24 字节，第一次分配])
  let kx = x0 + 24 * bw + 1.5
  field(kx, 3.5, 4, [#mono("the\\0")], ink)
  content((kx, 4.25), anchor: "west", small[第二次分配])
  line((x0 + 20 * bw, 3.5), (x0 + 20 * bw, 3.1), (kx + 2 * bw, 3.1), (kx + 2 * bw, 3.45),
    stroke: 0.8pt + ink, mark: arrow(ink))

  // 本步：一次分配
  content((0, 1.65), anchor: "west", small[柔性数组\ 成员])
  field(x0, 1.4, 4, [#mono("hash")], ink)
  field(x0 + 4 * bw, 1.4, 4, [#mono("count")], ink)
  field(x0 + 8 * bw, 1.4, 2, [#mono("len")], ink)
  field(x0 + 10 * bw, 1.4, 4, [#mono("key[]")], accent)
  content((x0, 2.15), anchor: "west",
    small[#mono("sizeof") 仍是 12 字节，键不算在内；#mono("malloc(sizeof *e + len + 1)") 一次分配])
  line((x0 + 10 * bw, 1.25), (x0 + 14 * bw, 1.25), stroke: 0.8pt + accent, mark: both(accent))
  content((x0 + 12 * bw, 1.15), anchor: "north",
    small(text(fill: accent)[键紧跟在头部后面，\ 偏移 10 正落在那两个填充字节上]))

  content((0, 0.3), anchor: "north-west", small[
    22 个不同的键上实测：分开分配要 44 次 #mono("malloc")、占住堆上 1056 个字节，
    合成一次之后是 22 次、528 个字节，正好一半。])
})
