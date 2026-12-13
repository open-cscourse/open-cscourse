// 第 4 步小结：四种做法把“什么时候释放”这个决定放在了不同的时刻，代价也就落在不同的地方。
// 蓝色是付出代价的时刻，红色是这种做法留下的失效方式。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let y = 1.4
  let h = 0.78
  line((0, y + h / 2), (13.0, y + h / 2), stroke: 0.9pt + ink, mark: arrow(ink))
  content((13.1, y + h / 2), anchor: "west", tiny[时间])
  let items = (
    (0.1, 2.9, [手工释放], [程序员在写每一条\ 执行路径时自己决定], [忘了释放就泄漏，\ 释放早了就悬空]),
    (3.3, 2.9, [所有权与借用], [编译器在编译期算出\ 每个值在哪里被丢弃], [环上的共享引用\ 仍然会泄漏]),
    (6.5, 2.9, [引用计数], [每次指针赋值都\ 更新一次计数], [环回收不掉，\ 级联释放会停顿]),
    (9.7, 3.2, [追踪式回收], [到时候停下程序，\ 从根开始走一遍图], [停顿与多留出来的\ 那部分空间]),
  )
  for (x, w, name, when, cost) in items {
    unit(draw, (x, y), (x + w, y + h), small(name), new: true)
    line((x + w / 2, y), (x + w / 2, y - 0.25), stroke: 0.8pt + ink)
    content((x + w / 2, y - 0.3), anchor: "north", tiny(when))
    content((x + w / 2, y + h + 0.12), anchor: "south", tiny(text(fill: warn, cost)))
  }
  content((0.1, y - 1.3), anchor: "north-west",
    tiny[越往右，程序员要操的心越少，运行时付的代价越多；四种做法的底层都还是前三步那台分配器])
})
