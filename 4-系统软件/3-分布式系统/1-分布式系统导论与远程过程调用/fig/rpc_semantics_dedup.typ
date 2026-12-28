// 4.3.1 至少一次重试重复扣款事故对比滑动窗口持久化幂等去重表机制图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 左栏 至少一次（At-least-once）非幂等重复副作用灾难 (0 .. 6.65)
  rect((0, 0.10), (6.65, 6.15), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.32, 5.84), anchor: "center", [*至少一次重试引发非幂等重复扣款*])

  let cx = 1.05
  let sx = 4.95
  line((cx, 5.05), (cx, 1.34), stroke: 1.0pt + ink)
  line((sx, 5.05), (sx, 1.34), stroke: 1.0pt + ink)
  content((cx, 5.28), anchor: "center", tiny[*客户端*])
  content((sx, 5.28), anchor: "center", tiny[*账户服务（初值 500）*])

  // 首传扣款成功但回包丢
  line((cx, 4.82), (sx, 4.42), stroke: 0.85pt + accent, mark: arrow(accent))
  content((2.85, 4.84), anchor: "center", tiny[`deduct(100)` 首传])
  unit(draw, (3.75, 3.78), (6.42, 4.32), tiny[首次扣减 `500 -> 400`], bg: okcol.lighten(88%), c: okcol)

  line((sx, 3.65), (2.55, 3.32), stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
  content((2.32, 3.28), anchor: "center", text(fill: warn, weight: "bold")[×])
  content((3.62, 3.24), anchor: "center", tiny(text(fill: warn)[响应 `OK` 途中丢失]))

  // 客户端超时重发 -> 二次误扣
  content((cx + 0.10, 2.98), anchor: "west", tiny(text(fill: warn)[超时重传]))
  line((cx, 2.66), (sx, 2.24), stroke: 0.85pt + warn, mark: arrow(warn))
  content((3.10, 2.68), anchor: "center", tiny(text(fill: warn)[`deduct(100)` 重传]))
  unit(draw, (3.75, 1.62), (6.42, 2.16), tiny(text(fill: warn)[*误扣两次 `400 -> 300`*]), bg: warn.lighten(88%), c: warn)
  line((sx, 1.50), (cx, 1.34), stroke: 0.85pt + warn, mark: arrow(warn))

  unit(draw, (0.22, 0.26), (6.42, 1.18),
    tiny[仅天然幂等操作（如覆盖写 `put(k,v)` 或只读查询）\
      在无去重表时可直接安全套用至少一次无限重试],
    bg: warn.lighten(92%), c: warn)

  // 右栏 客户端序号 + 服务端持久化滑动窗口去重表 (6.92 .. 14.18, 内部宽 6.80cm -> 每行 <= 24 字)
  rect((6.92, 0.10), (W, 6.15), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.55, 5.84), anchor: "center", [*唯一请求号与持久化滑动窗口去重闭环*])

  unit(draw, (7.15, 4.58), (13.95, 5.52),
    tiny[*客户端附带三元幂等头* `(cid=C7, seq=42, ack=40)`\
      `seq` 标识逻辑调用，`ack` 通告 `<=40` 的响应已收妥可裁剪],
    new: true)

  line((10.55, 4.58), (10.55, 4.22), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (7.15, 3.22), (13.95, 4.20),
    tiny[*服务端先按 `ack` 裁剪旧记录，再查验 `(C7, seq=42)`*\
      若 `seq <= 已裁剪水位`（迟到远古重传包），立即拒绝执行],
    bg: white, c: ink)

  line((8.80, 3.22), (8.80, 2.82), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((12.30, 3.22), (12.30, 2.82), stroke: 0.85pt + purple, mark: arrow(purple))

  unit(draw, (7.15, 1.32), (10.42, 2.80),
    tiny[*分支一 首次抵达未命中*\
      执行扣款 `500 -> 400`\
      业务变更与去重缓存结果\
      *同本地事务落盘*后回包],
    bg: okcol.lighten(90%), c: okcol)

  unit(draw, (10.68, 1.32), (13.95, 2.80),
    tiny[*分支二 重传包命中缓存*\
      *跳过业务逻辑*零副作用\
      直接重放缓存值 `400`\
      若在途执行则合并等待],
    bg: purple.lighten(91%), c: purple)

  unit(draw, (7.15, 0.26), (13.95, 1.14),
    tiny[*工程效果* 客户端超时重试配合服务端原子持久化去重表\
      在节点崩溃重启与丢包下达成单次生效的可观测调用语义],
    bg: accent.lighten(91%), c: accent)
})
