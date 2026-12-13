// 四种内核结构。蓝色是跑在内核态、出错就拖垮整台机器的那部分代码。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let col = (0, 3.65, 7.3, 10.95)
  let w = 3.2
  let titles = ("宏内核", "微内核", "混合内核", "外核")
  let notes = (
    [全部服务都在内核态，子系统之间直接调函数],
    [内核只留地址空间、线程与消息，服务是普通进程],
    [结构像微内核，服务仍在内核态以省掉消息],
    [内核只做保护与复用，抽象交给链接进程序的库],
  )
  // 每一栏的内容：(名字, 是否在内核态)
  let stacks = (
    (("文件系统", true), ("网络栈", true), ("驱动", true), ("内存与调度", true)),
    (("文件系统", false), ("网络栈", false), ("驱动", false), ("线程 地址空间 消息", true)),
    (("文件系统", true), ("网络栈", true), ("驱动", true), ("消息 线程 地址空间", true)),
    (("库里的文件系统与网络栈", false), ("库里的驱动", false), ("多路复用与保护", true), ("", false)),
  )
  for (c, x) in col.enumerate() {
    content((x + w / 2, 4.9), small(titles.at(c)))
    content((x, 4.55), anchor: "north-west",
      box(width: (w + 0.3) * 1cm, par(leading: 0.4em, text(size: 6.2pt, notes.at(c)))))
    // 应用
    rect((x, 3.15), (x + w, 3.6), radius: 0.05, stroke: 0.6pt + ink, fill: white)
    content((x + w / 2, 3.375), small[应用程序])
    let st = stacks.at(c)
    for (k, (nm, kern)) in st.enumerate() {
      if nm == "" { continue }
      let y = 2.55 - k * 0.58
      rect((x, y), (x + w, y + 0.48), radius: 0.05,
        stroke: 0.6pt + (if kern { accent } else { ink }),
        fill: if kern { accent.lighten(86%) } else { grey })
      content((x + w / 2, y + 0.24), text(size: 6.2pt, fill: if kern { accent } else { ink }, nm))
    }
  }
  // 说明
  content((0, 0.15), anchor: "west",
    small[蓝色的方块跑在内核态，它们共用一个地址空间，任何一处写坏内存都可能拖垮整台机器；灰色的方块跑在用户态，坏了可以单独重启。])
})
