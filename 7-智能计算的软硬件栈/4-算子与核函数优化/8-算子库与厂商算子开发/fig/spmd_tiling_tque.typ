// 7.4.8 32 字节对齐多核 SPMD 切分与核内 TQue 四步生命周期原语
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上半区 主机端 TilingData 对齐切分 (y: 3.65 .. 6.85)
  rect((0.0, 3.65), (18.0, 6.85), radius: 0.16, fill: bg_grey, stroke: 0.8pt + c_grey)
  content((9.0, 6.42), anchor: "center",
    text(fill: ink, weight: "medium")[主机端 `TilingData` 对齐切分（总长 1005 个 FP16 元素，16 元素为 32 字节块）])

  box_node(draw, (0.40, 4.05), (4.55, 5.95),
    [
      #text(fill: c_blue, weight: "medium")[Core 0] \
      #small[偏移 0，长 256 \ 2 个 128 满块]
    ],
    tone: "blue")

  box_node(draw, (4.75, 4.05), (8.90, 5.95),
    [
      #text(fill: c_blue, weight: "medium")[Core 1] \
      #small[偏移 256，长 256 \ 2 个 128 满块]
    ],
    tone: "blue")

  box_node(draw, (9.10, 4.05), (13.25, 5.95),
    [
      #text(fill: c_blue, weight: "medium")[Core 2] \
      #small[偏移 512，长 256 \ 2 个 128 满块]
    ],
    tone: "blue")

  box_node(draw, (13.45, 4.05), (17.60, 5.95),
    [
      #text(fill: c_orange, weight: "medium")[Core 3（尾核）] \
      #small[偏移 768，长 237 \ 128 满块 + 109 尾块]
    ],
    tone: "orange")

  // 下半区 核内 TQue 四步原语闭环 (y: 0.0 .. 3.20)
  rect((0.0, 0.0), (18.0, 3.20), radius: 0.16, fill: bg_grey, stroke: 0.8pt + c_grey)
  content((9.0, 2.78), anchor: "center",
    text(fill: ink, weight: "medium")[核内 `TQue` 四步队列原语与跨单元隐式同步闭环])

  let steps = (
    (0.40, 4.35, "blue", c_blue, [`1. AllocTensor`], [从空闲池取片上槽位]),
    (4.82, 8.77, "blue", c_blue, [`2. EnQue`], [发异步指令并推入就绪]),
    (9.24, 13.19, "green", c_green, [`3. DeQue`], [跨队列事件等待后取出]),
    (13.66, 17.60, "orange", c_orange, [`4. FreeTensor`], [消费毕归还槽位复用]),
  )

  for i in range(4) {
    let (x1, x2, tn, col, t1, t2) = steps.at(i)
    box_node(draw, (x1, 0.55), (x2, 2.30),
      [
        #text(fill: col, weight: "medium")[#t1] \
        #small[#t2]
      ],
      tone: tn)
    if i < 3 {
      let nx = steps.at(i + 1).at(0)
      line((x2 + 0.03, 1.42), (nx - 0.03, 1.42), stroke: 0.85pt + c_grey, mark: arrow(c_grey))
    }
  }
})
