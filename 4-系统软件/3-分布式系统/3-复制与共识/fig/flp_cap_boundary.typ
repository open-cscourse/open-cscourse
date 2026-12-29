#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  boxnode(draw, (0.0, 2.3), (5.1, 6.3),
    small[纯异步网络 FLP 边界\ 难分崩溃与极慢报文\ 单机故障二价态拉锯\ 无确定协议兼具安全与终止],
    bg: bad.lighten(92%), c: bad)

  boxnode(draw, (5.8, 4.45), (11.0, 6.3),
    small[CAP 选 CP 路线\ 少数派分区拒写\ 保线性一致性],
    bg: accent.lighten(90%), c: accent)

  boxnode(draw, (5.8, 2.3), (11.0, 4.15),
    small[CAP 选 AP 路线\ 双侧继续接纳写入\ 退化为最终一致],
    bg: purple.lighten(92%), c: purple)

  boxnode(draw, (11.7, 2.3), (16.8, 6.3),
    small[部分同步准则\ 任意分区死守安全\ 杜绝双主脑裂\ 延迟有界恢复活性],
    bg: okcol.lighten(90%), c: okcol)

  line((5.1, 5.2), (5.8, 5.35), stroke: 0.85pt + accent, mark: arrow(accent))
  line((5.1, 3.4), (5.8, 3.25), stroke: 0.85pt + purple, mark: arrow(purple))
  line((11.0, 5.35), (11.7, 4.6), stroke: 0.85pt + okcol, mark: arrow(okcol))

  boxnode(draw, (0.0, 0.2), (16.8, 1.75),
    small[PACELC 模型：分区（P）时权衡可用（A）与强一致（C）；无分区（E）时权衡低延迟（L）与强一致（C）],
    bg: muted, c: ink)
})
