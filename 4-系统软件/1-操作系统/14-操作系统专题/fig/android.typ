// Android 在 Linux 之上加的三层，以及一次绑定器调用的路径。
// 蓝色是 Android 加上去的部分，灰色是底下原封不动的 Linux。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 两个应用，各有自己的用户标识
  unit(draw, (0, 2.6), (3.0, 3.9), box(width: 2.7cm, align(center, small[应用 A\
    #tiny[uid 10123，私有目录只有它能读]])), new: true)
  unit(draw, (3.4, 2.6), (6.4, 3.9), box(width: 2.7cm, align(center, small[应用 B\
    #tiny[uid 10124，要用相机得先拿到权限]])), new: true)
  // 框架层
  unit(draw, (0, 1.5), (6.4, 2.3), box(width: 6.0cm, align(center, small[框架服务：活动管理、包管理、窗口、传感器\
    #tiny[意图在这里被解析成某个具体组件，权限也在这里检查]])), new: true)
  // 内核
  rect((0, 0.0), (6.4, 1.2), radius: 0.12, stroke: 1pt + ink, fill: grey)
  content((2.1, 0.6), box(width: 3.9cm, align(center, small[Linux 内核\
    #tiny[进程、地址空间、调度、文件系统照旧，几项移动端的改动另算]])))
  unit(draw, (4.4, 0.25), (6.2, 0.95), small[绑定器驱动], new: true, w: 0.9pt)
  // 一次调用的路径：A 发出意图，框架找到 B 的组件，数据经绑定器拷一次
  line((1.5, 2.6), (1.5, 2.3), stroke: 0.9pt + accent, mark: arrow(accent))
  line((5.3, 1.5), (5.3, 1.0), stroke: 0.9pt + accent, mark: biarrow(accent))
  line((4.9, 2.3), (4.9, 2.6), stroke: 0.9pt + accent, mark: arrow(accent))
  content((6.6, 3.2), anchor: "west", box(width: 6.9cm, tiny[
    *为什么不用现成的那几种。* 管道与套接字只传字节流，谁调谁、调的是哪个方法、参数怎么编码
    都得应用自己约定，而且发送方到内核、内核到接收方要拷两趟。绑定器把远程过程调用做成内核设施：
    接口用一种定义语言写出来、由工具生成代理与桩；服务先到一个注册表登记；
    数据直接拷进接收方事先映射好的缓冲区，只拷一次；文件描述符和对象引用可以随消息一起传过去；
    接收方有一个线程池等着收活，调用方的线程阻塞到它返回。
    代价是这套东西只在同一台机器上成立，而且框架层自己变成了必须可信的那一块。]))
})
