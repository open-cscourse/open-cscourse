// 模块化分层抑制耦合爆炸与端到端系统设计论点对照图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 左栏：全互连紧耦合 vs 模块化分层与强制隔离
  rect((0, 0.58), (6.92, 6.05), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((3.46, 5.68), anchor: "center", [*用模块化、分层与强制隔离管住复杂性*])

  // 左上小图：6 节点全互连网状耦合
  rect((0.26, 2.82), (3.32, 5.32), radius: 0.10, stroke: 0.75pt + warn, fill: white)
  let cx = 1.79
  let cy = 4.38
  let r = 0.64
  let pts = range(6).map(i => (
    cx + r * calc.cos(i * 60deg),
    cy + r * calc.sin(i * 60deg),
  ))
  for i in range(6) {
    for j in range(i + 1, 6) {
      line(pts.at(i), pts.at(j), stroke: 0.55pt + warn.lighten(20%))
    }
  }
  for p in pts {
    circle(p, radius: 0.10, fill: warn.lighten(80%), stroke: 0.7pt + warn)
  }
  content((1.79, 3.22), anchor: "center", tiny(text(fill: warn)[*全互连紧耦合*\ $6$ 部件含 $15$ 条交互边]))

  // 右上小图：清晰分层窄接口
  rect((3.58, 2.82), (6.66, 5.32), radius: 0.10, stroke: 0.75pt + accent, fill: white)
  let ly = (4.76, 4.20, 3.64)
  let lnames = ([高层应用模块], [系统服务模块], [底层硬件模块])
  for k in range(3) {
    unit(draw, (3.85, ly.at(k)), (6.39, ly.at(k) + 0.38), tiny(lnames.at(k)), new: true, w: 0.7pt)
  }
  line((5.12, 4.76), (5.12, 4.58), stroke: 0.75pt + accent, mark: arrow(accent))
  line((5.12, 4.20), (5.12, 4.02), stroke: 0.75pt + accent, mark: arrow(accent))
  content((5.12, 3.22), anchor: "center", tiny(text(fill: accent)[*分层窄接口*\ 仅相邻层经契约交互]))

  unit(draw, (0.26, 0.76), (6.66, 2.60),
    tiny[*软模块化与强制模块化的工程取舍*\ 同进程函数调用开销极低，但越界指针可破坏全局状态\ 特权级、独立地址空间与跨机消息可强制阻断错误传播\ 代价是每次跨越保护边界须支付系统调用或通信延迟],
    bg: white, c: ink, w: 0.75pt)

  // 右栏：端到端论点（End-to-End Argument）
  let dx = 7.28
  rect((dx, 0.58), (W, 6.05), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content(((dx + W) / 2, 5.68), anchor: "center", text(fill: accent)[*端到端系统设计论点与常见路径优化*])

  unit(draw, (dx + 0.26, 3.55), (W - 0.26, 5.32),
    tiny[*低层完备恢复的盲区（可靠文件传输示例）*\ 即使每段链路都校验重传，路由内存翻转、网卡损坏\ 或接收端写盘截断仍会出错，底层无法独自兜底正确性],
    bg: warn.lighten(93%), c: warn, w: 0.75pt)

  unit(draw, (dx + 0.26, 1.88), (W - 0.26, 3.36),
    tiny[*端到端职责分配准则*\ 语义完整性与最终正确性由源宿应用端点负责核验\ 低层子系统仅做轻量优化以降低高层重传恢复频率],
    new: true, w: 0.8pt)

  unit(draw, (dx + 0.26, 0.76), (W - 0.26, 1.70),
    tiny[*保持简单与演进迭代*\ 先实现最小闭环原型，再按实测热点定向迭代加速],
    bg: white, c: accent, w: 0.75pt)

  content((W / 2, 0.18), anchor: "center",
    small[模块化与强制隔离限制故障波及半径，端到端原则避免在低层堆叠冗余状态机])
})
