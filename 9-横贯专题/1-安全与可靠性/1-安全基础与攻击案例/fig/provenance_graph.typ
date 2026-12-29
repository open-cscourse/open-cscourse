// 9.1.1 系统调用因果溯源有向图的单调时间戳反向寻根与正向污染剪枝
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 顶部图例条
  box_node(draw, (0.20, 5.25), (5.50, 5.95), tiny[蓝框表示外部网络端点], tone: "blue")
  box_node(draw, (5.95, 5.25), (11.25, 5.95), tiny[橙框表示受污染实体集], tone: "orange")
  box_node(draw, (11.70, 5.25), (17.20, 5.95), tiny[灰框表示时间剪枝排除项], tone: "grey")

  let cw = 2.84
  let cg = 0.70
  let cx(i) = 0.20 + i * (cw + cg)

  // 列 0
  box_node(draw, (cx(0), 3.25), (cx(0) + cw, 4.70),
    small[攻击源套接字\ `203.0.113.9`], tone: "blue", w: 1.0pt)
  box_node(draw, (cx(0), 0.35), (cx(0) + cw, 1.80),
    small[启动配置文件\ `nginx.conf`], tone: "grey")

  // 列 1
  box_node(draw, (cx(1), 3.25), (cx(1) + cw, 4.70),
    small[服务守护进程\ `proc:nginx`], tone: "orange")
  box_node(draw, (cx(1), 0.35), (cx(1) + cw, 1.80),
    small[事后良性访客\ `192.0.2.8`], tone: "grey")

  // 列 2
  box_node(draw, (cx(2), 3.25), (cx(2) + cw, 4.70),
    small[异常派生外壳\ `proc:/bin/sh`], tone: "orange")

  // 列 3
  box_node(draw, (cx(3), 3.25), (cx(3) + cw, 4.70),
    small[落地木马文件\ `/tmp/drop`], tone: "orange")
  box_node(draw, (cx(3), 0.35), (cx(3) + cw, 1.80),
    small[告警后门进程\ `proc:backdoor`], tone: "orange", w: 1.1pt)

  // 列 4
  box_node(draw, (cx(4), 3.25), (cx(4) + cw, 4.70),
    small[敏感口令文件\ `/etc/shadow`], tone: "orange", bg: white)
  box_node(draw, (cx(4), 0.35), (cx(4) + cw, 1.80),
    small[外泄接收端点\ `198.51.100.4`], tone: "blue")

  // 正向系统调用因果边
  line((cx(0) + cw, 3.98), (cx(1), 3.98), stroke: 1.0pt + c_orange, mark: arrow(c_orange))
  content((cx(0) + cw + cg / 2, 4.30), anchor: "center", tiny[`t=10`])

  line((cx(0) + cw, 1.08), (cx(1), 3.55), stroke: 0.8pt + c_grey, mark: arrow(c_grey))
  content((cx(0) + cw - 0.05, 2.25), anchor: "east", tiny[`t=5`])

  line((cx(1) + cw / 2, 1.80), (cx(1) + cw / 2, 3.25), stroke: 0.8pt + c_grey, mark: arrow(c_grey))
  content((cx(1) + cw / 2 + 0.12, 2.22), anchor: "west", tiny[`t=16` 剪枝])

  line((cx(1) + cw, 3.98), (cx(2), 3.98), stroke: 1.0pt + c_orange, mark: arrow(c_orange))
  content((cx(1) + cw + cg / 2, 4.30), anchor: "center", tiny[`t=12`])

  line((cx(2) + cw, 3.98), (cx(3), 3.98), stroke: 1.0pt + c_orange, mark: arrow(c_orange))
  content((cx(2) + cw + cg / 2, 4.30), anchor: "center", tiny[`t=15`])

  line((cx(3) + cw / 2, 3.25), (cx(3) + cw / 2, 1.80), stroke: 1.0pt + c_orange, mark: arrow(c_orange))
  content((cx(3) + cw / 2 + 0.12, 2.52), anchor: "west", tiny[`t=18`])

  line((cx(4), 3.60), (cx(3) + cw, 1.50), stroke: 0.95pt + bad, mark: arrow(bad))
  content((cx(4) - 0.02, 2.95), anchor: "west", tiny(text(fill: bad)[`t=21` 告警]))

  line((cx(3) + cw, 1.08), (cx(4), 1.08), stroke: 1.0pt + c_orange, mark: arrow(c_orange))
  content((cx(3) + cw + cg / 2, 1.40), anchor: "center", tiny[`t=24`])

  // 绿色虚线反向因果寻根路径（沿中走廊 y = 2.75，不压任何节点与标签）
  line((cx(3), 1.25), (cx(2) + cw / 2, 1.25), (cx(2) + cw / 2, 2.75),
    (cx(0) + cw / 2, 2.75), (cx(0) + cw / 2, 3.25),
    stroke: (paint: c_green, thickness: 1.0pt, dash: "dashed"), mark: arrow(c_green))
  content((cx(2) + cw / 2, 0.72), anchor: "center",
    tiny(text(fill: c_green)[反向寻根遵循时间单调约束\ 锁定零号入口]))
})
