// 4.3.4 在线集群成员变更脑裂防护与端到端容错线性一致键值服务闭环图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.15

  // 左栏 在线成员变更脑裂隐患与安全过渡协议 (0 .. 7.04)
  rect((0, 0.10), (7.04, 6.35), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.52, 6.03), anchor: "center", [*在线集群成员变更脑裂与安全重配置*])

  unit(draw, (0.22, 4.26), (6.82, 5.70),
    tiny[*非原子直接切换 `3 -> 5` 引发双多数派脑裂*\
      各节点收到新配置日志存在时间差，新老视图并存\
      `S1, S2` 仍按旧配置 $C_"old"$ 凑够 `2/3` 选出主 `S1`\
      `S3..S5` 按新配置 $C_"new"$ 凑够 `3/5` 同时选出主 `S3`],
    bg: warn.lighten(91%), c: warn)

  unit(draw, (0.22, 2.28), (6.82, 4.00),
    tiny[*安全协议一 联合共识（Joint Consensus $C_"old,new"$）*\
      先追加过渡配置 $C_"old,new"$（节点收到即刻生效）\
      过渡期选举与提交须#strong[同时]获 $C_"old"$ 与 $C_"new"$ 多数派\
      待 $C_"old,new"$ 提交落定后再追加纯新配置 $C_"new"$],
    bg: accent.lighten(90%), c: accent)

  unit(draw, (0.22, 0.30), (6.82, 2.02),
    tiny[*安全协议二 单节点增删（Single-Server Change）*\
      单次配置变更仅允许增删 `1` 个投票节点（`3->4->5`）\
      鸽巢原理保证任意旧多数派与新多数派必有公共交集\
      新机先以无票 `Learner` 追平快照再单步升为投票节点],
    bg: okcol.lighten(90%), c: okcol)

  // 右栏 容错线性一致键值服务闭环 (7.28 .. 14.15)
  rect((7.28, 0.10), (W, 6.35), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.71, 6.03), anchor: "center", [*端到端容错线性一致键值服务闭环*])

  unit(draw, (7.50, 4.52), (10.08, 5.66),
    tiny[*客户端存根*\
      缓存主节点路由\
      带 `(cid, seq)`],
    bg: white, c: ink)

  unit(draw, (10.64, 4.52), (13.93, 5.66),
    tiny[*当前 Leader 共识层*\
      非主返回重定向提示\
      写请求追加共识日志],
    bg: accent.lighten(90%), c: accent)

  line((10.08, 5.09), (10.64, 5.09), stroke: 0.85pt + accent, mark: arrow(accent))
  line((12.28, 4.52), (12.28, 3.92), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((12.16, 4.22), anchor: "east", tiny(text(fill: okcol)[多数派落盘提交]))

  unit(draw, (7.50, 2.22), (13.93, 3.90),
    tiny[*确定性复制状态机（键值表与内嵌去重表同步演进）*\
      按序应用指令前先查状态机内 `dedup[cid]`\
      若 `seq <= last_seq` 直接回放旧结果，禁二次改写\
      新序号则原子执行 `Put / Append` 并更新去重记录],
    bg: okcol.lighten(90%), c: okcol)

  unit(draw, (7.50, 0.30), (13.93, 1.96),
    tiny[*为何去重表必须内嵌于复制状态机与快照内部*\
      旧主提交应用后若在回包前断电，客户端会向新主重传\
      去重表随日志全员复制并入快照，新主方能拦截重复执行],
    bg: purple.lighten(92%), c: purple)
})
