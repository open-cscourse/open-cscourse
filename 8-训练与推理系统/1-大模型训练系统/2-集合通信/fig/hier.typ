// 第 5 步：分层全归约。机内带宽远高于跨机，于是先在机内归约、只让少量数据过网络。
// 图中的链路速率引自 NVIDIA 的公开资料，见正文的参考来源，不是本机实测。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let node(x0, name) = {
    rect((x0 - 0.2, 0.3), (x0 + 4.4, 1.55), radius: 0.1,
      stroke: (paint: luma(150), thickness: 0.5pt, dash: "dashed"), fill: luma(248))
    content((x0 + 2.1, 1.68), anchor: "south", small(name))
    for i in range(4) {
      unit(draw, (x0 + i * 1.1, 0.5), (x0 + i * 1.1 + 0.9, 1.0), tiny[卡 #i])
    }
    line((x0, 1.15), (x0 + 4.0, 1.15), stroke: 1.2pt + accent)
    for i in range(4) { line((x0 + i * 1.1 + 0.45, 1.0), (x0 + i * 1.1 + 0.45, 1.15), stroke: 0.6pt + accent) }
    content((x0 + 2.0, 1.22), anchor: "south", tiny(text(fill: accent)[机内高带宽互连]))
  }
  node(0.0, [节点 0])
  node(6.4, [节点 1])
  // 交换机
  unit(draw, (4.3, -0.9), (6.5, -0.3), tiny[交换机：可在此处做网内归约], new: true, w: 1.2pt,
    bg: warn.lighten(85%))
  line((1.8, 0.5), (4.6, -0.3), mark: arrow(ink), stroke: 0.7pt + ink)
  line((8.2, 0.5), (6.2, -0.3), mark: arrow(ink), stroke: 0.7pt + ink)
  content((3.0, -0.52), anchor: "east", tiny[网络链路])
  content((7.9, -0.52), anchor: "west", tiny[网络链路])
  // 三个阶段
  for (i, t) in ((0, [① 先在机内做归约散播，每张卡留下 1/8 的结果]),
                 (1, [② 再跨机做全归约，每张卡只把这 1/8 送上网络]),
                 (2, [③ 最后在机内全收集，把合好的结果散回每张卡])).enumerate() {
    content((0.0, -1.35 - i * 0.36), anchor: "north-west", tiny(t.at(1)))
  }
  content((0.0, -2.6), anchor: "north-west", note(10.6cm)[过网络的数据量从每张卡一整份降到 1/8 份，代价是多一次机内全收集。第四代 NVLink 为每块 Hopper 架构的 GPU 提供 900 GB/s，而一个 NDR InfiniBand 端口是 400 Gb/s 即 50 GB/s，两者差一个数量级，分层因此值得；具体倍数随代际而变，不能当成普遍结论。])
})
