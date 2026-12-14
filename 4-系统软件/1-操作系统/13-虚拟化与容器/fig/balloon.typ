// 内存超售的两件事。蓝色是气球驱动那一条路：监控器不自己挑页，而是让客户机内核
// 按自己的策略交出若干页；灰色是监控器直接换页时出现的双重换页。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 上：监控器自己换页
  content((0, 3.0), anchor: "west", small[监控器自己挑页])
  unit(draw, (2.6, 2.7), (4.8, 3.3), tiny[监控器把一页\ 写进交换区])
  unit(draw, (5.4, 2.7), (7.8, 3.3), tiny[客户机内核又决定\ 换出同一页])
  unit(draw, (8.4, 2.7), (10.4, 3.3), tiny[先换进来\ 再写出去], col: warn, bg: warn.lighten(85%))
  line((4.8, 3.0), (5.4, 3.0), stroke: 0.8pt + ink, mark: arrow(ink))
  line((7.8, 3.0), (8.4, 3.0), stroke: 0.8pt + ink, mark: arrow(ink))
  // 下：气球驱动
  content((0, 1.4), anchor: "west", small[气球驱动])
  unit(draw, (2.6, 1.1), (4.8, 1.7), tiny[监控器让气球\ 胀大 N 页], new: true)
  unit(draw, (5.4, 1.1), (7.8, 1.7), tiny[驱动向客户机的\ 页分配器申请], new: true)
  unit(draw, (8.4, 1.1), (10.4, 1.7), tiny[客户机按自己的策略\ 回收，页交还监控器],
    col: good, bg: good.lighten(85%))
  line((4.8, 1.4), (5.4, 1.4), stroke: 0.8pt + accent, mark: arrow(accent))
  line((7.8, 1.4), (8.4, 1.4), stroke: 0.8pt + accent, mark: arrow(accent))
  content((2.6, 0.75), anchor: "north-west", tiny[
    客户机全程不知道有监控器存在，换哪一页由最了解情况的那一方决定。])
})
