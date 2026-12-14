// 嵌入式系统的分层：上面几层是可移植的，只有最下面一层认得具体的寄存器。
// 右边列出被整个去掉的那几样东西。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let layers = (
    ("应用线程", "死循环，等事件、做处理", false),
    ("实时内核", "就绪队列、优先级抢占、信号量与邮箱", false),
    ("板级支持包", "一块板子要实现的那组接口：串口、堆、开关中断、建上下文与切换", true),
    ("芯片移植层", "寄存器定义与读写宏，同步接口由异步接口加一次等待做出来", true),
    ("硬件", "处理器、直接存储器访问、串口、外部存储", false),
  )
  for (i, l) in layers.enumerate() {
    let y = -i * 0.92
    unit(draw, (0, y - 0.74), (7.6, y), align(left, box(width: 7.2cm)[
      #small(strong(l.at(0)))　#tiny(l.at(1))
    ]), new: l.at(2))
  }
  // 右侧：被去掉的东西
  content((8.0, -0.1), anchor: "north-west", small[为了让最坏情况封得住，干脆不要：])
  let gone = ("虚拟内存与请求调页", "运行期动态分配（只用静态分配或不可释放的堆）",
              "不可预测的缓存与推测", "多级反馈这类靠猜的调度")
  for (i, g) in gone.enumerate() {
    content((8.2, -0.75 - i * 0.6), anchor: "west",
      tiny(text(fill: warn)[× ] + text(fill: ink.lighten(15%), g)))
  }
  content((8.0, -3.5), anchor: "north-west", box(width: 6.2cm, tiny[
    换来的是：一次上下文切换与一次中断响应的最坏值都可以逐条数指令算出来；
    付出的是通用性，同一份二进制换一块板子就要重做板级支持包。]))
})
