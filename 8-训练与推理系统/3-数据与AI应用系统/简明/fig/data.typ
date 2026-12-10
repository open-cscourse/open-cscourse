// 模型的两个入口和一个出口。
// stage 0 两个入口一个出口，1 语料流水线，2 上下文预算与检索，3 智能体循环，4 出口上的检查，5 数据的三种住处。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)

#canvas(length: 0.8cm, {
  import draw: *
  let m = (end: ">", fill: ink, scale: 0.7)
  let ma = (end: ">", fill: accent, scale: 0.7)
  let mb = (end: ">", fill: bad, scale: 0.7)

  if stage == 0 {
    rect((4.6, -0.9), (7.6, 1.5), radius: 0.12, stroke: 1.4pt + ink, fill: luma(244))
    content((6.1, 0.65), text(size: 9pt)[模型])
    content((6.1, 0.0), text(size: 7.5pt)[一个参数固定\ 的函数])
    // 入口一：语料
    rect((0, 1.8), (3.4, 3.0), radius: 0.1, stroke: 1.3pt + accent, fill: accent.lighten(65%))
    content((1.7, 2.4), text(size: 8.5pt)[入口一\ 训练时的语料])
    line((3.4, 2.4), (6.1, 2.4), (6.1, 1.5), stroke: 1.4pt + accent, mark: ma)
    content((4.75, 2.75), text(size: 7.5pt, fill: accent)[几个月一次])
    // 入口二：上下文
    rect((0, -2.6), (3.4, -1.4), radius: 0.1, stroke: 1.3pt + accent, fill: accent.lighten(80%))
    content((1.7, -2.0), text(size: 8.5pt)[入口二\ 运行时的上下文窗口])
    line((3.4, -2.0), (6.1, -2.0), (6.1, -0.9), stroke: 1.4pt + accent, mark: ma)
    content((4.75, -1.65), text(size: 7.5pt, fill: accent)[每次请求一次])
    // 出口
    line((7.6, 0.3), (9.4, 0.3), stroke: 1.4pt + ink, mark: m)
    rect((9.4, -0.3), (12.6, 0.9), radius: 0.1, stroke: 1.3pt + ink, fill: luma(240))
    content((11.0, 0.3), text(size: 8.5pt)[出口：生成的文字])
    content((11.0, -0.8), text(size: 7.5pt)[基准、验证器、评审、线上监控])
    // 回流
    line((11.0, 0.9), (11.0, 3.9), (1.7, 3.9), (1.7, 3.0),
      stroke: (dash: "dashed", thickness: 1.2pt, paint: bad), mark: mb)
    content((6.4, 4.2), text(size: 8pt, fill: bad)[被判为好的输出又变成下一轮的训练数据])
    content((6.3, -3.5), text(size: 8.5pt)[模型只见过语料里的东西，运行时只看得见窗口里的东西，])
    content((6.3, -4.15), text(size: 8.5pt)[所以围绕它的系统管的就是这两个入口和一个出口])
  } else if stage == 1 {
    let steps = (
      (7.6, [几十亿张原始网页], accent.lighten(55%)),
      (6.4, [抽出正文，判别语种], accent.lighten(62%)),
      (5.0, [按质量打分，扔掉模板页和垃圾页], accent.lighten(70%)),
      (3.6, [去重：完全相同的和几乎相同的], accent.lighten(78%)),
      (2.8, [去掉有害内容与个人信息], accent.lighten(86%)),
      (2.2, [按领域配比], luma(238)),
    )
    let cx = 4.0
    for (i, st) in steps.enumerate() {
      let (w, lab, col) = st
      let y = -i * 1.15
      rect((cx - w / 2, y), (cx + w / 2, y + 0.8), radius: 0.06, stroke: 1pt + ink, fill: col)
      content((8.3, y + 0.4), anchor: "west", text(size: 8pt, lab))
      if i < 5 { line((cx, y), (cx, y - 0.35), stroke: 1pt + ink, mark: m) }
    }
    content((6.6, -6.9), text(size: 8.5pt, fill: bad)[留下的常常只有百分之几到百分之十几，而今天一次预训练要十万亿词元量级])
    content((-0.4, -3.45), anchor: "east", text(size: 8pt, fill: bad)[还要在这里查一遍\ 评测题目有没有混进来])
    line((-0.3, -3.45), (2.1, -3.45), stroke: 1pt + bad, mark: mb)
  } else if stage == 2 {
    // 上下文窗口是一块预算
    let W = 12.0
    let segs = ((1.6, [系统提示], accent.lighten(55%)), (1.4, [工具说明], accent.lighten(65%)),
                (3.4, [检索到的片段], accent.lighten(72%)), (2.6, [历史对话], accent.lighten(82%)),
                (1.0, [本轮], accent.lighten(88%)), (2.0, [留给回答], luma(240)))
    let x = 0
    for (w, lab, col) in segs {
      rect((x, 2.2), (x + w, 3.1), stroke: 1pt + ink, fill: col)
      content((x + w / 2, 2.65), text(size: 7.5pt, lab))
      x += w
    }
    content((W / 2, 3.55), text(size: 8.5pt)[上下文窗口是一块固定大小的预算，所有要让模型看见的东西都得挤进来])
    // 检索流水线
    let boxes = ([文档], [切成小块], [算成向量], [向量库], [取最近几块], [重排], [放进窗口])
    for (i, b) in boxes.enumerate() {
      let x = i * 1.98
      rect((x, 0), (x + 1.7, 0.85), radius: 0.06, stroke: 1pt + accent,
        fill: if i == 6 { accent.lighten(60%) } else { accent.lighten(85%) })
      content((x + 0.85, 0.425), text(size: 6.5pt, b))
      if i < 6 { line((x + 1.7, 0.425), (x + 1.98, 0.425), stroke: 0.9pt + accent, mark: ma) }
    }
    content((6.0, -0.75), text(size: 8.5pt)[与其把知识写进参数，不如在提问的时候把相关的几段找出来放进窗口])
    content((6.0, -1.45), text(size: 8.5pt, fill: bad)[放进去的是什么，模型就只能用什么；放得太多，要紧的那几句反而被淹没])
  } else if stage == 3 {
    let R = 2.3
    let names = ([想：下一步做什么], [做：调用一个工具], [看：读回工具的输出])
    let pts = ((0, R), (R * 0.87, -R * 0.5), (-R * 0.87, -R * 0.5))
    for (i, p) in pts.enumerate() {
      circle(p, radius: 0.95, stroke: 1.3pt + accent, fill: accent.lighten(82%))
      content(p, text(size: 7.5pt)[#(i + 1)])
      let lp = if i == 0 { (0, R + 1.45) } else { (p.at(0) * 1.3, p.at(1) - 1.5) }
      content(lp, text(size: 8pt, names.at(i)))
    }
    for i in range(3) {
      let a = pts.at(i)
      let b = pts.at(calc.rem(i + 1, 3))
      line((a.at(0) * 0.62 + b.at(0) * 0.38, a.at(1) * 0.62 + b.at(1) * 0.38),
        (a.at(0) * 0.38 + b.at(0) * 0.62, a.at(1) * 0.38 + b.at(1) * 0.62),
        stroke: 1.3pt + accent, mark: ma)
    }
    // 上下文不断变长
    let x0 = 7.0
    for k in range(5) {
      rect((x0, 2.4 - k * 0.85), (x0 + 1.2 + k * 0.95, 3.0 - k * 0.85),
        stroke: 0.9pt + bad, fill: bad.lighten(88%))
      content((x0 - 0.25, 2.7 - k * 0.85), anchor: "east", text(size: 7pt)[第 #(k + 1) 轮])
    }
    content((x0 + 2.6, 3.5), text(size: 8pt, fill: bad)[每一轮的观察都要留在窗口里])
    content((x0 + 2.6, -1.7), text(size: 8pt)[所以要摘要、要把中间结果写到文件里])
    content((3.6, -4.3), text(size: 8.5pt)[智能体就是把这个循环跑很多遍，窗口是它唯一的工作台])
  } else if stage == 4 {
    rect((0, 0), (2.2, 1.2), radius: 0.08, stroke: 1.2pt + ink, fill: luma(242))
    content((1.1, 0.6), text(size: 8pt)[题目])
    line((2.2, 0.6), (3.2, 0.6), stroke: 1.2pt + ink, mark: m)
    rect((3.2, 0), (5.4, 1.2), radius: 0.08, stroke: 1.2pt + ink, fill: luma(242))
    content((4.3, 0.6), text(size: 8pt)[模型])
    line((5.4, 0.6), (6.4, 0.6), stroke: 1.2pt + ink, mark: m)
    rect((6.4, 0), (8.6, 1.2), radius: 0.08, stroke: 1.2pt + ink, fill: luma(242))
    content((7.5, 0.6), text(size: 8pt)[回答])
    let js = ([对一次答案：\ 精确匹配], [能跑的代码：\ 跑一遍测试], [开放的回答：\ 让另一个模型评], [线上：\ 看用户的反应])
    for (i, j) in js.enumerate() {
      let x = i * 3.1
      rect((x, -2.6), (x + 2.7, -1.4), radius: 0.08, stroke: 1.1pt + accent, fill: accent.lighten(82%))
      content((x + 1.35, -2.0), text(size: 7.5pt, j))
      line((7.5, 0.0), (x + 1.35, -1.4), stroke: 0.8pt + accent, mark: ma)
    }
    content((5.2, -3.3), text(size: 8.5pt)[越往右越接近真正关心的东西，也越难自动化、越贵])
    // 污染
    line((1.1, 1.2), (1.1, 2.6), (11.0, 2.6), (11.0, 1.4), stroke: (dash: "dashed", thickness: 1.2pt, paint: bad), mark: mb)
    content((6.0, 2.95), text(size: 8pt, fill: bad)[题目一旦混进训练语料，这把尺子就不再量得准])
    rect((9.6, 0.2), (12.4, 1.4), radius: 0.08, stroke: 1.2pt + bad, fill: bad.lighten(90%))
    content((11.0, 0.8), text(size: 8pt, fill: bad)[训练语料])
  } else if stage == 5 {
    let cols = (
      ([表], [按条件找出若干行], [先写日志再改数据，\ 崩溃后照日志重做；\ 写得快就按层合并，\ 读得快就建索引]),
      ([向量], [按相似度找出邻居], [把每段话算成一个向量，\ 几亿个向量里精确找最近的\ 太慢，于是只找"大概最近"]),
      ([图], [顺着关系一跳一跳地找], [每个顶点收邻居的消息、\ 更新自己、再发出去，\ 难处是访存毫无规律]),
    )
    for (i, c) in cols.enumerate() {
      let (title, q, how) = c
      let x = i * 4.6
      rect((x, 0), (x + 4.0, 1.0), radius: 0.08, stroke: 1.3pt + accent, fill: accent.lighten(62%))
      content((x + 2.0, 0.5), text(size: 9pt, title))
      content((x + 2.0, -0.6), text(size: 8pt, q))
      content((x + 2.0, -2.2), text(size: 7.5pt, how))
    }
    content((6.3, -3.7), text(size: 8.5pt)[三种问法对应三种索引结构。数据放在哪里、问得动问不动，决定了上面的应用能做成什么样])
  }
})
