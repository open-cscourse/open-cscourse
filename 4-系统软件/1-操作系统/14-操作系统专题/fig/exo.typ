// 同一件事（打开一个文件并读一块数据）在三种结构里由谁来做。
// 蓝色在内核态，灰色在用户态；外核那一列内核里只剩保护与复用。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let col = (0.0, 4.2, 8.4)
  let titles = ("宏内核", "微内核", "外核加库操作系统")
  for (i, t) in titles.enumerate() {
    content((col.at(i) + 1.8, 4.9), anchor: "south", small(strong(t)))
  }
  // 宏内核
  unit(draw, (col.at(0), 4.0), (col.at(0) + 3.6, 4.6), small[应用：`read(fd, …)`])
  unit(draw, (col.at(0), 1.4), (col.at(0) + 3.6, 3.7), box(width: 3.2cm, align(center, small[内核\
    #tiny[名字解析、权限检查、页缓存、文件系统、块层、驱动，全在一个地址空间里]])), new: true)
  line((col.at(0) + 1.8, 4.0), (col.at(0) + 1.8, 3.7), stroke: 0.9pt + accent, mark: arrow(accent))
  content((col.at(0) + 1.8, 1.3), anchor: "north", tiny[一次系统调用])
  // 微内核
  unit(draw, (col.at(1), 4.0), (col.at(1) + 3.6, 4.6), small[应用：`read(fd, …)`])
  unit(draw, (col.at(1), 3.0), (col.at(1) + 1.7, 3.7), small[文件系统服务])
  unit(draw, (col.at(1) + 1.9, 3.0), (col.at(1) + 3.6, 3.7), small[磁盘驱动服务])
  unit(draw, (col.at(1), 1.4), (col.at(1) + 3.6, 2.7), box(width: 3.2cm, align(center, small[微内核\
    #tiny[只有地址空间、线程与进程间通信；请求与应答合成一个调用，小消息走寄存器，大消息改页映射]])), new: true)
  for x in (0.85, 2.75) {
    line((col.at(1) + x, 4.0), (col.at(1) + x, 3.7), stroke: 0.8pt + accent, mark: biarrow(accent))
    line((col.at(1) + x, 3.0), (col.at(1) + x, 2.7), stroke: 0.8pt + accent, mark: biarrow(accent))
  }
  content((col.at(1) + 1.8, 1.3), anchor: "north", tiny[每道边界一次往返])
  // 外核
  unit(draw, (col.at(2), 2.8), (col.at(2) + 3.6, 4.6), box(width: 3.2cm, align(center, small[应用 + 库操作系统\
    #tiny[自己的文件布局、自己的缓存替换、自己的网络栈；磁盘块号和物理页号直接看得见]])))
  unit(draw, (col.at(2), 1.4), (col.at(2) + 3.6, 2.5), box(width: 3.2cm, align(center, small[外核\
    #tiny[只做保护与复用：这块磁盘、这页物理内存、这个端口归谁；缺页与收回处理器都上调给应用]])), new: true)
  line((col.at(2) + 1.8, 2.8), (col.at(2) + 1.8, 2.5), stroke: 0.9pt + accent, mark: biarrow(accent))
  content((col.at(2) + 1.8, 1.3), anchor: "north", tiny[只在分配与收回时进内核])
  // 底部一句
  content((0, 0.75), anchor: "north-west", box(width: 11.8cm, tiny[
    三种结构划界的位置不同，要付的账也不同：宏内核里子系统随便协作而内部没有任何隔离；
    微内核把最不可靠的驱动挪到用户态，代价是每道边界上千周期；
    外核让每个应用定制自己的抽象，代价是共享与兼容都要有人另外补上，而共享恰恰最难定制。]))
})
