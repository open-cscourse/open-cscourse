// 9.1.1 系统调用因果溯源有向图（System Provenance Graph）反向寻根与正向影响追踪图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.95

  rect((0, 0.08), (W, 5.92), radius: 0.11, fill: white, stroke: 0.85pt + ink)
  content((W / 2, 5.58), anchor: "center", [*系统调用因果溯源有向图（遵循单调时间戳约束反向定位零号入口、正向剪枝锁定污染集）*])

  // 图例条（4 项均留足宽度）
  unit(draw, (0.25, 4.68), (3.35, 5.20), tiny[*浅蓝框* 网络套接字端点], new: true)
  unit(draw, (3.60, 4.68), (6.85, 5.20), tiny[*红框* 受污染进程与文件], bg: warn.lighten(90%), c: warn)
  unit(draw, (7.10, 4.68), (10.40, 5.20), tiny[*灰框* 时间规则剪枝项], bg: grey, c: ink)
  unit(draw, (10.65, 4.68), (13.70, 5.20), tiny[*绿虚线* 逆向因果寻根], bg: ok.lighten(92%), c: ok)

  // 5 列节点，每列宽 2.24 cm，间距 0.56 cm，边距 0.25 cm -> 0.50 + 5*2.24 + 4*0.56 = 13.94 cm
  // 上排 y = 3.05..4.25，中走廊 y = 1.65..3.05（供时间标注与绿色反向寻根通道），下排 y = 0.35..1.55
  let cw = 2.16
  let cg = 0.66
  let cx(i) = 0.25 + i * (cw + cg)

  // 列0
  unit(draw, (cx(0), 3.05), (cx(0) + cw, 4.25),
    align(center)[#small[*外部攻击套接字*]\ #tiny[`203.0.113.9`\ 零号突破入口]],
    new: true, w: 0.95pt)

  unit(draw, (cx(0), 0.35), (cx(0) + cw, 1.55),
    align(center)[#small[*历史配置文件*]\ #tiny[`nginx.conf`\ 启动期只读加载]],
    bg: grey, c: ink)

  // 列1
  unit(draw, (cx(1), 3.05), (cx(1) + cw, 4.25),
    align(center)[#small[*Web 服务进程*]\ #tiny[`proc nginx`\ 解析漏洞触发]],
    bg: warn.lighten(90%), c: warn)

  unit(draw, (cx(1), 0.35), (cx(1) + cw, 1.55),
    align(center)[#small[*良性访客套接字*]\ #tiny[`192.0.2.8`\ 派生后正常访问]],
    bg: grey, c: ink)

  // 列2
  unit(draw, (cx(2), 3.05), (cx(2) + cw, 4.25),
    align(center)[#small[*命令解释进程*]\ #tiny[`proc /bin/sh`\ 异常派生子进程]],
    bg: warn.lighten(90%), c: warn)

  // 列3
  unit(draw, (cx(3), 3.05), (cx(3) + cw, 4.25),
    align(center)[#small[*投放木马文件*]\ #tiny[`/tmp/drop`\ 写入恶意载荷]],
    bg: warn.lighten(90%), c: warn)

  unit(draw, (cx(3), 0.35), (cx(3) + cw, 1.55),
    align(center)[#small[*检测告警进程*]\ #tiny[`proc backdoor`\ `t=21` 触发告警]],
    bg: warn.lighten(82%), c: warn, w: 1.05pt)

  // 列4
  unit(draw, (cx(4), 3.05), (cx(4) + cw, 4.25),
    align(center)[#small[*敏感凭据文件*]\ #tiny[`/etc/shadow`\ 遭违规读取]],
    bg: gold.lighten(90%), c: gold)

  unit(draw, (cx(4), 0.35), (cx(4) + cw, 1.55),
    align(center)[#small[*外泄控制端点*]\ #tiny[`198.51.100.4`\ 窃密连接外传]],
    new: true, c: warn)

  // 正向因果边
  line((cx(0) + cw, 3.65), (cx(1), 3.65), stroke: 0.9pt + warn, mark: arrow(warn))
  content((cx(0) + cw + cg / 2, 3.92), anchor: "center", tiny(text(fill: warn)[`t=10`]))

  line((cx(0) + cw, 0.95), (cx(1), 3.25), stroke: 0.75pt + ink, mark: arrow(ink))
  content((cx(0) + cw - 0.05, 1.92), anchor: "east", tiny[`t=5` 读入])

  line((cx(1) + cw / 2, 1.55), (cx(1) + cw / 2, 3.05), stroke: 0.75pt + ink, mark: arrow(ink))
  content((cx(1) + cw / 2 + 0.10, 1.88), anchor: "west", tiny[`t=16` 剪枝])

  line((cx(1) + cw, 3.65), (cx(2), 3.65), stroke: 0.9pt + warn, mark: arrow(warn))
  content((cx(1) + cw + cg / 2, 3.92), anchor: "center", tiny(text(fill: warn)[`t=12`]))

  line((cx(2) + cw, 3.65), (cx(3), 3.65), stroke: 0.9pt + warn, mark: arrow(warn))
  content((cx(2) + cw + cg / 2, 3.92), anchor: "center", tiny(text(fill: warn)[`t=15`]))

  line((cx(3) + cw / 2, 3.05), (cx(3) + cw / 2, 1.55), stroke: 0.9pt + warn, mark: arrow(warn))
  content((cx(3) + cw / 2 + 0.10, 2.30), anchor: "west", tiny(text(fill: warn)[`t=18` 执行]))

  line((cx(4), 3.35), (cx(3) + cw, 1.35), stroke: 0.85pt + gold, mark: arrow(gold))
  content((cx(4) - 0.02, 2.70), anchor: "west", tiny(text(fill: gold)[`t=21` 读]))

  line((cx(3) + cw, 0.95), (cx(4), 0.95), stroke: 0.9pt + warn, mark: arrow(warn))
  content((cx(3) + cw + cg / 2, 1.22), anchor: "center", tiny(text(fill: warn)[`t=24`]))

  // 走中走廊（y = 2.52）的清晰折线反向寻根路径，不压任何框和文字
  line((cx(3), 1.20), (cx(2) + cw / 2, 1.20), (cx(2) + cw / 2, 2.52), (cx(0) + cw / 2, 2.52), (cx(0) + cw / 2, 3.05),
    stroke: (paint: ok, thickness: 0.95pt, dash: "dashed"), mark: arrow(ok))
  content((cx(2) + cw / 2, 0.78), anchor: "center", align(center, tiny(text(fill: ok)[反向回溯仅沿 $t_("in") <= t_("out")$\ 入边定位零号入口])))
})
