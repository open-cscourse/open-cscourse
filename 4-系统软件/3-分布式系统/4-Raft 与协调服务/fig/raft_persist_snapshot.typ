#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (6.3, 7.60), radius: 0.16, fill: panel, stroke: 0.75pt + muted.lighten(35%))
  content((3.15, 7.15), anchor: "center", text(weight: "bold", fill: ink)[崩溃恢复持久化边界])

  boxnode(draw, (0.4, 3.40), (5.9, 6.60),
    small[回包前必先 `fsync` 落盘\ 1. `current_term` 防任期回退\ 2. `voted_for` 防同任期双投\ 3. `log[]` 防承诺丢失],
    bg: bad.lighten(91%), c: bad)

  boxnode(draw, (0.4, 0.45), (5.9, 2.95),
    small[易失内存状态\ `commit_index` / `last_applied`\ 重启由快照与心跳重建],
    bg: white, c: ink)

  rect((6.7, 0), (17.6, 7.60), radius: 0.16, fill: panel, stroke: 0.75pt + muted.lighten(35%))
  content((12.15, 7.15), anchor: "center", text(weight: "bold", fill: ink)[检查点快照截断与慢副本安装])

  boxnode(draw, (7.1, 4.35), (12.8, 6.60),
    small[检查点快照（裁除前缀 1..5）\ `last_included_index = 5, T2`\ `kv_store` + 去重表 `dedup`],
    bg: accent.lighten(90%), c: accent)

  boxnode(draw, (13.2, 4.35), (17.2, 6.60),
    small[活跃后缀日志\ 索引 `6, 7, 8`\ 凭坐标 `5` 验前驱],
    bg: okcol.lighten(90%), c: okcol)

  line((9.95, 4.35), (9.95, 3.10), stroke: 0.95pt + purple, mark: arrow(purple))
  content((13.4, 3.72), anchor: "center", small(text(fill: purple)[`next_index <= 5` 发送 `InstallSnapshot`]))

  boxnode(draw, (7.1, 0.45), (17.2, 3.05),
    small[落后慢副本接收完整快照镜像\ 原子替换状态机与去重表，推进 `last_applied = 5`],
    bg: purple.lighten(92%), c: purple)
})
