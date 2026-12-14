// 第 2 步：条件变量的一次等待与一次通知。蓝色是这一步新加的挂起与唤醒，
// pthread_cond_wait 把“放掉锁”和“睡下去”做成一件不可分割的事。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  axis(draw, 0.6, 10.2, 0.25, [时间])
  // 消费者一行
  content((0.5, 2.25), anchor: "east", small[消费者])
  unit(draw, (0.6, 2.0), (2.0, 2.5), tiny[取锁、查条件])
  unit(draw, (2.0, 2.0), (6.6, 2.5), tiny[`pthread_cond_wait`：放掉锁，挂起], new: true)
  unit(draw, (6.6, 2.0), (8.2, 2.5), tiny[重新取锁、重查], new: true)
  unit(draw, (8.2, 2.0), (9.6, 2.5), tiny[取走元素])
  // 生产者一行
  content((0.5, 0.95), anchor: "east", small[生产者])
  unit(draw, (3.2, 0.7), (4.5, 1.2), tiny[取锁、放入])
  unit(draw, (4.5, 0.7), (5.7, 1.2), tiny[`signal`、放锁], new: true)
  // 从通知指向唤醒
  line((5.1, 1.2), (5.1, 1.55), (7.0, 1.55), (7.0, 1.95),
    stroke: (paint: accent, thickness: 0.9pt, dash: "dashed"), mark: arrow(accent))
  content((5.0, 1.6), anchor: "west", tiny(text(fill: accent)[内核把它挪回就绪队列]))
  content((2.6, 2.6), anchor: "south", tiny(text(fill: accent)[这段时间锁在别人手里，队列可以被改]))
  content((0.0, 3.1), anchor: "west", small[
    挂起的线程一个周期也不占。实测等一次的处理器开销约 13 微秒，整段跑下来浪费 0.049 秒，
    唤醒延迟 20 微秒。])
})
