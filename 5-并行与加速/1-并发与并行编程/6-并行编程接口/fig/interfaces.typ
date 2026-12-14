// 四种接口各把什么交给程序员、各把什么藏起来，以及本机上同一个计算的实测时间。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let col = (0.0, 2.65, 5.3, 7.95)
  let head = ([向量内建函数], [OpenMP], [MPI], [协程与通道])
  let hand = (
    [车道数、对齐、尾部、水平相加],
    [哪些变量私有、循环怎么分、同步在哪里],
    [进程编号、每段数据放哪、每一次收发],
    [什么时候让出执行权、通道的容量],
  )
  let hide = ([取指与译码只做一遍], [线程的创建与汇合], [网络、协议与缓冲], [线程与栈的管理])
  let scale = ([一个核内], [一个地址空间内], [任意多台机器], [一条线程内的许多执行流])
  let meas = ([13.4 倍], [1.99 倍], [1.99 倍（4 进程）], [1.95 倍])
  for i in range(4) {
    unit(draw, (col.at(i), 3.9), (col.at(i) + 2.45, 4.35), small(head.at(i)), new: true)
    unit(draw, (col.at(i), 2.85), (col.at(i) + 2.45, 3.75), align(left, note(2.3cm, hand.at(i))))
    unit(draw, (col.at(i), 2.0), (col.at(i) + 2.45, 2.7), align(left, note(2.3cm, hide.at(i))))
    unit(draw, (col.at(i), 1.05), (col.at(i) + 2.45, 1.9), align(left, note(2.3cm, scale.at(i))))
    unit(draw, (col.at(i), 0.6), (col.at(i) + 2.45, 1.0), small(meas.at(i)), new: true)
  }
  for (y, t) in ((4.12, [接口]), (3.3, [交给程序员]), (2.35, [藏起来]), (1.48, [适用规模]),
                 (0.8, [本机实测])) {
    content((-0.15, y), anchor: "east", small(t))
  }
  content((-1.5, 0.2), anchor: "north-west", note(11.5cm)[四种接口回答的是同一个问题的不同层：把工作分给谁，以及分完之后数据怎么对上。越往右一次能调动的机器越多，程序员要亲手写的东西也越多；最右边那一种调动的不是更多硬件，而是让一条线程上同时有许多没结束的执行流。])
})
