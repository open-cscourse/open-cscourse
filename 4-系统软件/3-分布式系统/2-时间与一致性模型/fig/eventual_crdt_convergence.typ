// 4.3.2 最终一致性并发冲突消解对比与半格 CRDT 自动确定性收敛机制图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 左栏 LWW 静默丢数据对比向量时钟兄弟分支合并 (0 .. 6.84)
  rect((0, 0.10), (6.84, 6.25), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.42, 5.94), anchor: "center", [*并发写入冲突消解的两条路径*])

  // 上框 物理时间戳最后写入胜出 LWW 缺陷
  unit(draw, (0.20, 3.32), (6.64, 5.60),
    tiny[*路径一 按物理时间戳最后写入胜出（LWW）*\
      副本 R1 在本地 `T=102ms` 为购物车加入 `"Book"`\
      副本 R2 时钟快 `8ms` 在 `T=106ms` 并发加 `"Pen"`\
      反熵同步时 LWW 仅留时间戳较大值 `{"Pen"}`\
      $=>$ *已确认成功的 `"Book"` 被静默覆盖永久丢失*],
    bg: warn.lighten(91%), c: warn)

  // 下框 向量时钟保留并发兄弟版本交应用合并
  unit(draw, (0.20, 0.28), (6.64, 3.08),
    tiny[*路径二 向量时钟保留并发兄弟版本（Siblings）*\
      R1 生成 `[1,0] {"Book"}` $parallel$ R2 生成 `[0,1] {"Pen"}`\
      存储识别二者互不支配，并列返回双分支交客户端\
      业务层按购物车语义取并集写回 `[1,1] {"Book","Pen"}`\
      （若对删除操作做纯集合并集，已删商品会异常复活）],
    new: true)

  // 右栏 半格代数与无冲突复制数据类型 CRDT (7.10 .. 14.18)
  rect((7.10, 0.10), (W, 6.25), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.64, 5.94), anchor: "center", [*基于并半格代数的 CRDT 无协调自动收敛*])

  // 半格三定律框
  unit(draw, (7.30, 4.38), (13.98, 5.60),
    tiny[*状态合并算子 $union.sq$ 构成并半格（Join-Semilattice）*\
      满足*交换律* $A union.sq B = B union.sq A$、*结合律*与*幂等律* $A union.sq A = A$\
      跨分区乱序、重复同步无需中心共识必然收敛至同一状态],
    bg: okcol.lighten(90%), c: okcol)

  // PN-Counter 框
  unit(draw, (7.30, 2.52), (13.98, 4.18),
    tiny[*正负计数器 PN-Counter（拆分各节点累加与累减槽位）*\
      各副本独占递增槽 `P[i]` 与递减槽 `N[i]`，读值 $sum P - sum N$\
      跨副本合并取逐槽最大值 `P[k] = max(A.P[k], B.P[k])`\
      借助 `max` 天然幂等交换性，杜绝重复广播引发双倍累加],
    new: true)

  // OR-Set 框
  unit(draw, (7.30, 0.28), (13.98, 2.32),
    tiny[*观察移除集合 OR-Set（唯一标签精准墓碑，并发加优先）*\
      每次 `add(e)` 绑定全局唯一新标签 `(node, seq)` 记入存活表\
      `remove(e)` 仅把本地*当前已观察到*的标签移入墓碑集 `T`\
      分区期并发 `add("Book", t2)` 与 `remove("Book", {t1})`\
      合并后 `t2` 未进墓碑得以保留，既防删后复活又保并发新增],
    bg: white, c: purple)
})
