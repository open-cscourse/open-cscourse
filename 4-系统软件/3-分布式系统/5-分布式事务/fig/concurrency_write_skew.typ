// 4.3.5 严格两阶段锁对比乐观并发控制，以及 MVCC 快照隔离写偏斜异常与 SSI 拦截图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 左栏 悲观 SS2PL 对比乐观 OCC (0 .. 6.92, y: 0.10 .. 7.15)
  rect((0, 0.10), (6.92, 7.15), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.46, 6.82), anchor: "center", [*悲观严格两阶段锁对比乐观并发控制*])

  // 子框一 SS2PL (0.18 .. 6.74, y: 3.85 .. 6.46)
  rect((0.18, 3.85), (6.74, 6.46), radius: 0.10, fill: white, stroke: 0.75pt + accent)
  content((3.46, 6.18), anchor: "center", tiny(text(fill: accent)[*强严格两阶段锁（SS2PL）持锁数随时间包络*]))

  line((0.65, 4.46), (6.30, 4.46), stroke: 0.75pt + ink, mark: arrow(ink))
  line((0.65, 4.46), (0.65, 5.82), stroke: 0.75pt + ink, mark: arrow(ink))
  content((0.44, 5.62), anchor: "center", tiny[锁])
  line((0.75, 4.50), (2.40, 5.56), (4.75, 5.56), (4.75, 4.50), stroke: 1.3pt + accent)
  circle((4.75, 5.56), radius: 0.08, fill: warn, stroke: none)
  content((1.58, 5.28), anchor: "center", tiny(text(fill: accent)[生长阶段]))
  content((3.58, 5.78), anchor: "center", tiny(text(fill: accent)[读写锁持续持有]))
  content((5.68, 5.14), anchor: "center", tiny(text(fill: warn)[提交或回滚点\ 统一释放全锁]))
  content((3.46, 4.12), anchor: "center", tiny[杜绝脏读与级联回滚；配等待图或 `Wound-Wait` 防死锁])

  // 子框二 OCC 三阶段 (0.18 .. 6.74, y: 0.28 .. 3.64)
  rect((0.18, 0.28), (6.74, 3.64), radius: 0.10, fill: white, stroke: 0.75pt + purple)
  content((3.46, 3.36), anchor: "center", tiny(text(fill: purple)[*乐观并发控制（OCC）无锁执行与提交前校验*]))

  unit(draw, (0.34, 1.65), (2.24, 3.00),
    tiny[*(1) 读取阶段*\ 无锁读版本\ 写私有工作区],
    bg: purple.lighten(92%), c: purple)
  line((2.26, 2.32), (2.52, 2.32), stroke: 0.8pt + purple, mark: arrow(purple))

  unit(draw, (2.54, 1.65), (4.42, 3.00),
    tiny[*(2) 校验阶段*\ 核验读集在此\ 期间是否被改],
    bg: warn.lighten(92%), c: warn)
  line((4.44, 2.32), (4.70, 2.32), stroke: 0.8pt + okcol, mark: arrow(okcol))

  unit(draw, (4.72, 1.65), (6.58, 3.00),
    tiny[*(3) 写入阶段*\ 校验通过落盘\ 冲突中止重试],
    bg: okcol.lighten(90%), c: okcol)

  content((3.46, 0.94), anchor: "center",
    tiny[低冲突读多写少场景免锁高吞吐\ 高冲突热点键频繁校验失败引发中止抖动])

  // 右栏 MVCC 快照隔离与写偏斜异常 (7.16 .. 14.18, y: 0.10 .. 7.15)
  rect((7.16, 0.10), (W, 7.15), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.67, 6.82), anchor: "center", [*MVCC 快照隔离写偏斜异常与 SSI 拦截*])

  unit(draw, (7.36, 5.56), (13.98, 6.46),
    tiny[*医院值班底线不变量（至少 `1` 名医生在岗）*\
      初始快照 `ts=10` 含 `Alice=在岗` 且 `Bob=在岗`（共 `2` 人）],
    bg: white, c: ink)

  // T1 与 T2 并发快照读写 (高 1.92 cm 容纳 5 行字)
  unit(draw, (7.36, 3.40), (10.42, 5.34),
    tiny[*事务 T1（Alice）*\
      `start_ts=10` 读快照\
      见 `2 人在岗 >= 2`\
      写 `Alice = 休假`\
      `commit_ts=15` 成功],
    new: true)

  unit(draw, (10.92, 3.40), (13.98, 5.34),
    tiny[*事务 T2（Bob）*\
      `start_ts=10` 读快照\
      见 `2 人在岗 >= 2`\
      写 `Bob = 休假`\
      `commit_ts=18` 成功],
    new: true)

  line((10.44, 4.58), (10.90, 4.58), stroke: 0.85pt + warn, mark: arrow(warn))
  line((10.90, 4.08), (10.44, 4.08), stroke: 0.85pt + warn, mark: arrow(warn))
  content((10.67, 4.84), anchor: "center", tiny(text(fill: warn)[`rw`]))
  content((10.67, 3.82), anchor: "center", tiny(text(fill: warn)[`rw`]))

  unit(draw, (7.36, 1.88), (13.98, 3.18),
    tiny[#text(fill: warn)[*写偏斜（Write Skew）违例结果*]\
      写集不相交（分改 `Alice` 与 `Bob`），绕过先提交者胜出\
      提交后快照 `ts=18` 剩 `0 人在岗`，击穿跨键业务不变量],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (7.36, 0.28), (13.98, 1.66),
    tiny[#text(fill: okcol)[*两类根治路径（恢复严格可串行化）*]\
      (1) *可串行化快照隔离（SSI）* 检测双向 `rw` 环中止后提交方\
      (2) *显式悲观提升* 用 `SELECT FOR UPDATE` 加排他锁串行化],
    bg: okcol.lighten(90%), c: okcol)
})
