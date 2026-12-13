// 第 6 步：稀疏文件。蓝色是真正分配了块的那一点点，中间一大段从来没有写过，
// 文件系统就不给它分配块，读到那里直接返回零。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(ink)
  let y = 1.6
  rect((0.0, y), (10.0, y + 0.7), stroke: 0.9pt + ink, fill: white)
  rect((0.0, y), (0.04, y + 0.7), stroke: none, fill: accent)
  rect((9.96, y), (10.0, y + 0.7), stroke: none, fill: accent)
  content((5.0, y + 0.35), tiny[从来没有写过，没有分配块，读出来全是零])
  line((0.0, y + 0.95), (10.0, y + 0.95), stroke: 0.6pt + ink, mark: both(ink))
  content((5.0, y + 1.0), anchor: "south", tiny[st_size 报出的表观大小 67108865 字节])
  line((9.8, y - 0.25), (10.0, y - 0.25), stroke: 0.9pt + accent, mark: both(accent))
  content((9.7, y - 0.3), anchor: "north-east",
    tiny(text(fill: accent)[st_blocks 算出的实际占用只有 4096 字节，差 16380 倍]))
  content((0.0, y - 0.95), anchor: "north-west", tiny[
    lseek 到 64 MiB 处写一个字节就得到这样一个文件。虚拟机镜像和数据库的预分配文件靠它省空间，\
    而不认识它的拷贝工具会把中间那一大段零原样写出来。])
})
