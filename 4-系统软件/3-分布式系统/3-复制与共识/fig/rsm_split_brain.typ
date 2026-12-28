// 4.3.3 确定性复制状态机公理与无仲裁主备网络分区双主脑裂机制图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 左栏 确定性复制状态机（RSM）与同步/异步主备 (0 .. 6.85)
  rect((0, 0.10), (6.85, 6.20), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.42, 5.88), anchor: "center", [*确定性复制状态机与主备复制模式*])

  unit(draw, (0.22, 4.54), (6.63, 5.52),
    tiny[*主节点剥离非确定性源并固化进操作日志*\
      时钟与随机数写为显式参数 `(op, k, v, ts)`],
    new: true)

  line((1.76, 4.54), (1.76, 4.10), stroke: 0.85pt + accent, mark: arrow(accent))
  line((5.09, 4.54), (5.09, 4.10), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (0.22, 2.86), (3.30, 4.08),
    tiny[*主副本状态机*\
      由初态 $S_0$ 按序执行\
      `#1 put` $->$ `#2 add`\
      演进至状态 $S_2$],
    bg: okcol.lighten(90%), c: okcol)

  unit(draw, (3.55, 2.86), (6.63, 4.08),
    tiny[*备副本状态机*\
      由初态 $S_0$ 严格按序\
      重放 `#1` $->$ `#2` 日志\
      严格收敛至同一 $S_2$],
    bg: okcol.lighten(90%), c: okcol)

  unit(draw, (0.22, 1.56), (6.63, 2.66),
    tiny[*操作日志复制* 仅传紧凑指令，省带宽但须确定执行\
      *状态转移复制* 直传脏内存页或块快照，带宽开销大],
    bg: white, c: ink)

  unit(draw, (0.22, 0.28), (6.63, 1.38),
    tiny[*同步复制* 等备节点落盘再回包，零丢失但受慢备拖累\
      *异步复制* 主落盘即回包，主损毁会丢未传尾部日志],
    bg: purple.lighten(92%), c: purple)

  // 右栏 无共识仲裁的主备切换在网络分区下触发双主脑裂 (7.12 .. 14.18)
  rect((7.12, 0.10), (W, 6.20), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.65, 5.88), anchor: "center", [*网络分区下无仲裁切换引发双主脑裂*])

  unit(draw, (7.35, 4.56), (10.35, 5.50),
    tiny[*分区左侧 客户端 A*\
      路由仍可达旧主节点\
      请求 `set x = 100`],
    bg: white, c: ink)

  unit(draw, (10.95, 4.56), (13.95, 5.50),
    tiny[*分区右侧 客户端 B*\
      连向自行升主的新主\
      请求 `set x = 200`],
    bg: white, c: ink)

  line((8.85, 4.56), (8.85, 3.98), stroke: 0.85pt + warn, mark: arrow(warn))
  line((12.45, 4.56), (12.45, 3.98), stroke: 0.85pt + warn, mark: arrow(warn))

  unit(draw, (7.35, 2.52), (10.35, 3.96),
    tiny(text(fill: warn)[*旧主 Primary 1*\
      仍自认唯一合法主\
      槽 `#9` 落盘 `x=100`\
      向客户端 A 回成功]),
    bg: warn.lighten(90%), c: warn)

  unit(draw, (10.95, 2.52), (13.95, 3.96),
    tiny(text(fill: warn)[*新主 Primary 2*\
      超时误判旧主已崩溃\
      槽 `#9` 落盘 `x=200`\
      向客户端 B 回成功]),
    bg: warn.lighten(90%), c: warn)

  // 中间红色网络分区断连线
  line((10.65, 4.25), (10.65, 2.25), stroke: (paint: warn, thickness: 1.2pt, dash: "dashed"))
  content((10.65, 2.02), anchor: "center", tiny(text(fill: warn)[*跨区心跳中断（两侧节点均存活）*]))

  unit(draw, (7.35, 0.28), (13.95, 1.72),
    tiny[*双主脑裂（Split-Brain）根源与破局原则*\
      超时无法区分对端真崩溃与链路断连，单凭心跳升主\
      必致同一日志槽分叉，破局须靠*多数派法定人数仲裁*],
    bg: warn.lighten(92%), c: warn)
})
