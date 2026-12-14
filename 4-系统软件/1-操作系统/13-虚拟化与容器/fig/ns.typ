// 第 4 步：同一个进程，两套视图。左右两栏的数字都由 ../code/ns.c 在本机测得。
// 蓝色是容器这一侧换掉的那几张表，灰色是宿主机原来的那几张，底下的内核只有一个。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let rows = (
    ([进程号], [`2383131`], [`1`]),
    ([主机名], [`opencscourse`], [`box`]),
    ([网络设备], [回环与 `ens4`], [只有一块回环]),
    ([`/proc` 下的进程], [全部几百个], [只有它自己一个]),
    ([挂载表], [宿主机的那一张], [自己挂的 `tmpfs` 与 `proc`]),
  )
  content((2.1, 4.9), anchor: "south", small[*宿主机上看到的*])
  content((6.9, 4.9), anchor: "south", small[*容器里看到的*])
  for (i, (name, l, r)) in rows.enumerate() {
    let y = 4.3 - i * 0.62
    content((0.1, y + 0.21), anchor: "west", tiny(name))
    unit(draw, (1.6, y), (3.9, y + 0.42), tiny(l))
    unit(draw, (5.3, y), (8.5, y + 0.42), tiny(r), new: true)
    line((3.9, y + 0.21), (5.3, y + 0.21), stroke: 0.7pt + accent, mark: biarrow(accent))
  }
  content((4.6, 1.25), anchor: "north", tiny[同一个进程])
  unit(draw, (0.1, 0.1), (8.5, 0.95),
    small[同一个 Linux 内核：命名空间换掉的只是它给出的视图，\ 控制组限住用量，能力集决定还剩下哪些特权动作])
})
