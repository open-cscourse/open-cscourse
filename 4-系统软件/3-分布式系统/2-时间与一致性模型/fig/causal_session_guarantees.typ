// 4.3.2 跨地域因果一致性与面向单客户端的四项会话保证机制图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 左栏 因果一致性 锁死因果序 放开并发序 (0 .. 6.98)
  rect((0, 0.10), (6.98, 6.15), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.49, 5.84), anchor: "center", [*广域复制下的因果一致性边界*])

  unit(draw, (0.20, 4.50), (6.78, 5.50),
    tiny[*免除跨洋同步锁步，本地副本就近低延迟落盘*\
      强制所有副本按同一顺序呈现*有因果依赖*的操作\
      允许无因果关联的*并发独立写入*在各副本异序生效],
    new: true)

  // 亚太副本与欧美副本观察对比
  unit(draw, (0.20, 2.54), (6.78, 4.30),
    tiny[*因果链严格保序* `W1(发原帖)` $->$ 读帖后 `W2(发评论)`\
      亚太副本与欧美副本均保证先应用 `W1` 再应用 `W2`\
      杜绝任何观察者出现“先见评论、查无原帖”的因果错乱],
    bg: okcol.lighten(90%), c: okcol)

  unit(draw, (0.20, 0.28), (6.78, 2.34),
    tiny[*并发写入允许异序* 用户甲 `W(a,1)` $parallel$ 用户乙 `W(b,2)`\
      亚太副本先收甲后收乙，观察序为 `W(a,1) -> W(b,2)`\
      欧美副本先收乙后收甲，观察序为 `W(b,2) -> W(a,1)`\
      虽弱于顺序一致，却属网络分区下*高可用最强因果边界*],
    bg: white, c: purple)

  // 右栏 面向单客户端体验的四项会话保证 (7.24 .. 14.18)
  rect((7.24, 0.10), (W, 6.15), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.71, 5.84), anchor: "center", [*客户端切换副本时的四项会话保证*])

  // 客户端携带会话版本向量切换副本示意
  unit(draw, (7.44, 4.38), (13.98, 5.50),
    tiny[*会话向量令牌* 客户端缓存已读 `R_vv` 与已写向量 `W_vv`\
      漂移至滞后 R2 时，核验副本版本 `R2.vv >= sess_vv`\
      未追平前令 R2 暂缓等待异步日志或重路由至已追平副本],
    bg: warn.lighten(92%), c: warn)

  // 2x2 矩阵展示四项会话保证 (每格宽 3.16 cm, 高 1.82 cm, 每行 <=11 汉字)
  let gw = 3.16
  let gx1 = 7.44
  let gx2 = 10.82

  unit(draw, (gx1, 2.36), (gx1 + gw, 4.16),
    tiny[*1. 读己之所写*\ `Read-your-writes`\
      用户改密或发帖之后\ 刷新页面必见自身刚\ 提交的修改免见旧态],
    new: true)

  unit(draw, (gx2, 2.36), (gx2 + gw, 4.16),
    tiny[*2. 单调读保证*\ `Monotonic Reads`\
      一旦读到版本 `v5` 后\ 后续任何读取绝不再\ 时光倒流退回旧版 `v3`],
    new: true)

  unit(draw, (gx1, 0.28), (gx1 + gw, 2.12),
    tiny[*3. 单调写保证*\ `Monotonic Writes`\
      同一客户端先后发出\ 的多笔写入在所有副\ 本严格按发出序执行],
    bg: okcol.lighten(90%), c: okcol)

  unit(draw, (gx2, 0.28), (gx2 + gw, 2.12),
    tiny[*4. 写后读跟随*\ `Writes-follow-reads`\
      读到他人版本 `v` 后\ 发起的新写入在各副\ 本必排在版本 `v` 之后],
    bg: okcol.lighten(90%), c: okcol)
})
