#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  boxnode(draw, (0.0, 4.1), (2.5, 6.3),
    small[客户端写\ 仅发首节点],
    bg: muted, c: ink)

  boxnode(draw, (3.2, 3.9), (7.1, 6.5),
    small[首节点 Head\ 定序追加日志\ `v1` 干净，`v2` 脏态],
    bg: accent.lighten(90%), c: accent)

  boxnode(draw, (7.9, 3.9), (11.8, 6.5),
    small[中间节点 Mid\ 逐跳流水转发\ `v1` 干净，`v2` 脏态],
    bg: accent.lighten(90%), c: accent)

  boxnode(draw, (12.6, 3.9), (16.8, 6.5),
    small[尾节点 Tail\ 落盘即全局提交\ `v2` 干净，发反向确认],
    bg: okcol.lighten(90%), c: okcol)

  line((2.5, 5.2), (3.2, 5.2), stroke: 0.85pt + accent, mark: arrow(accent))
  line((7.1, 5.55), (7.9, 5.55), stroke: 0.85pt + accent, mark: arrow(accent))
  line((11.8, 5.55), (12.6, 5.55), stroke: 0.85pt + accent, mark: arrow(accent))
  line((12.6, 4.75), (11.8, 4.75), stroke: (paint: okcol, thickness: 0.85pt, dash: "dashed"), mark: arrow(okcol))
  line((7.9, 4.75), (7.1, 4.75), stroke: (paint: okcol, thickness: 0.85pt, dash: "dashed"), mark: arrow(okcol))

  boxnode(draw, (0.0, 0.4), (8.1, 3.0),
    small[CRAQ 干净版本快路径\ 任意节点命中干净态直接本地返回\ 强一致读吞吐随副本数线性扩展],
    bg: okcol.lighten(90%), c: okcol)

  boxnode(draw, (8.7, 0.4), (16.8, 3.0),
    small[CRAQ 脏版本回查与故障摘除\ 命中在途脏版本向尾节点查已提交号\ 节点崩溃由配置服务摘除并直连前后继],
    bg: purple.lighten(92%), c: purple)
})
