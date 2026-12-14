// 第 6 步：隔离强度可以按“还有多少个系统调用能打到宿主机内核”来量。
// 条的长度是允许的系统调用数，数字取自 Anjali 等人 VEE 2020 的表 1，总数按 350 算。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let rows = (
    ([普通进程], 350, [全部 350 个], warn, [宿主机内核就是边界]),
    ([容器], 306, [除去 44 个，还剩 306 个], warn, [共用一个内核，\ 内核的一个漏洞就是逃逸面]),
    ([gVisor，用宿主机网络], 68, [68 个], accent, [系统调用先交给一个\ 用 Go 写的用户态内核]),
    ([gVisor，不用宿主机网络], 53, [53 个], accent, []),
    ([Firecracker], 36, [36 个], good, [客户机只碰得到\ 处理器与几个虚拟设备]),
  )
  let x0 = 4.0
  let u = 0.008
  for (i, (name, n, label, c, note)) in rows.enumerate() {
    let y = 2.6 - i * 0.56
    content((x0 - 0.15, y + 0.19), anchor: "east", tiny(name))
    rect((x0, y), (x0 + n * u, y + 0.38), radius: 0.05, fill: c.lighten(80%), stroke: 0.5pt + c)
    content((x0 + n * u + 0.1, y + 0.19), anchor: "west", tiny(label))
    content((x0 + 5.3, y + 0.19), anchor: "west", tiny(note))
  }
})
