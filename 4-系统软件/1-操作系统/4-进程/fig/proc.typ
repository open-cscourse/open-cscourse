// 第 0 步：进程的两半。左边是程序看得见的地址空间，右边是内核里的记账。
// 右边各项的数字由 ../code/p0.c 在本机读出。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左半：地址空间
  rect((0, 0.2), (3.4, 5.4), radius: 0.1, stroke: 1pt + ink, fill: white)
  content((1.7, 5.18), small[地址空间（23 段映射）])
  let segs = (
    ("栈 rw-p", grey),
    ("共享库与动态链接器", grey),
    ("堆 rw-p", grey),
    ("可执行文件 rw-p", grey),
    ("可执行文件 r--p ×2", grey),
    ("可执行文件 r-xp", grey),
    ("可执行文件 r--p", grey),
  )
  for (k, (nm, c)) in segs.enumerate() {
    let y = 4.35 - k * 0.56
    rect((0.25, y), (3.15, y + 0.46), radius: 0.04, stroke: 0.6pt + ink, fill: c)
    content((1.7, y + 0.23), small(nm))
  }

  // 右半：内核里的记账
  rect((5.4, 0.2), (10.6, 5.4), radius: 0.1, stroke: 1pt + accent, fill: accent.lighten(96%))
  content((8.0, 5.18), small(text(fill: accent)[内核里的一个 `task_struct`]))
  let rows = (
    ("进程号 1879615、父进程号 1879605", true),
    ("描述符表：0 → /dev/null，1、2 → 同一个管道", true),
    ("工作目录、根目录、umask", true),
    ("状态 R、线程数 1、所在的运行队列", false),
    ("常驻 1732 KiB、地址空间 2552 KiB", false),
    ("用户与组、权能、资源限制", false),
    ("信号处理函数与待处理信号集合", false),
    ("指向上面那张页表的指针", false),
  )
  for (k, (nm, hot)) in rows.enumerate() {
    let y = 4.55 - k * 0.56
    rect((5.6, y), (10.4, y + 0.46), radius: 0.04,
      stroke: 0.6pt + if hot { accent } else { ink },
      fill: if hot { accent.lighten(82%) } else { white })
    content((5.75, y + 0.23), anchor: "west", small(nm))
  }
  line((5.6, 0.63), (3.4, 0.63), stroke: 0.9pt + ink, mark: arrow(ink))

  // /proc 这个入口
  content((4.4, 3.45), anchor: "south", small(text(fill: accent)[`/proc/<pid>/`]))
  line((5.4, 3.2), (4.1, 3.2), stroke: 0.9pt + accent, mark: arrow(accent))
  content((0, -0.3), anchor: "west", small[
    `/proc` 下的每一项都是右边某个字段的文字形式：`maps` 是页表，`fd` 是描述符表，`status` 是其余各项。])
  content((0, -0.8), anchor: "west", small[
    蓝色的三项会被后面几步改动：`fork` 复制它们，`execve` 保住它们，重定向改的正是描述符表。])
})
