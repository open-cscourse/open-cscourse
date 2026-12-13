// 第 5 步：扁平设备树的格式。左边是整块数据的四个部分，右边是结构块里一个节点的记号序列。
// 全部字段都是大端的 32 位整数，每一项都对齐到四字节。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 5.3), anchor: "south-west", small[a1 指向的这一整块数据（本机实测 6052 字节）])
  unit(draw, (0, 4.0), (4.4, 5.2), small[头部 40 字节：magic = 0xd00dfeed\ totalsize、四个块的偏移\ version = 17], new: true)
  unit(draw, (0, 3.2), (4.4, 4.0), small[内存保留块：成对的地址与长度])
  unit(draw, (0, 2.0), (4.4, 3.2), small[结构块：节点与属性的记号序列], new: true)
  unit(draw, (0, 1.2), (4.4, 2.0), small[字符串块：属性名集中放在这里])

  content((5.4, 5.3), anchor: "south-west", small[结构块里串口那个节点的样子])
  unit(draw, (5.4, 4.4), (11.6, 5.2), align(left, mono(`1  "serial@10000000"`)), new: true)
  unit(draw, (5.4, 3.4), (11.6, 4.3), align(left, mono[
    3  len=16  nameoff → "reg"\
    00000000 10000000 00000000 00000100
  ]), new: true)
  unit(draw, (5.4, 2.4), (11.6, 3.3), align(left, mono[
    3  len=9   nameoff→"compatible"\
    "ns16550a"
  ]), new: true)
  unit(draw, (5.4, 1.6), (11.6, 2.3), align(left, mono(`2`)), new: true)
  content((11.8, 4.8), anchor: "west", small[1 开一个节点])
  content((11.8, 3.85), anchor: "west", small[3 是一条属性\ 地址与长度各\ 占两个单元])
  content((11.8, 2.85), anchor: "west", small[属性名要到\ 字符串块里取])
  content((11.8, 1.95), anchor: "west", small[2 关这个节点])
  line((4.4, 2.6), (5.4, 2.6), stroke: 1pt + accent, mark: arrow(accent))
})
