// 四个进程映射同一个 8 MiB 的共享库，各自的驻留集都是 8212 kB，
// 但按共享进程数分摊之后每个只有 2059 kB 上下，物理内存里只有一份。
// 数字由 ../code/hold.c 从 /proc/self/smaps 里读出，../code/test.py 核对。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ab = arrow(accent)
  for i in range(4) {
    unit(draw, (i * 2.6, 3.4), (i * 2.6 + 2.2, 4.1), small[进程 #(i + 1)\ 虚拟地址各不相同])
    line((i * 2.6 + 1.1, 3.4), (i * 2.6 + 1.1, 2.6), (4.9, 2.6), (4.9, 2.2),
      stroke: 0.9pt + accent, mark: ab)
  }
  unit(draw, (2.0, 1.5), (7.8, 2.2), small[`libblob.so` 的只读页，物理内存里 8212 kB，只有一份],
    new: true)
  content((9.0, 1.85), anchor: "west", small[每个进程报出的 Rss 都是 8212 kB，\ Pss 都在 2059 kB 上下，恰是四分之一])
  content((4.9, 1.2), anchor: "north",
    small[可写的数据页则是写时复制的，一个进程改了它就得到自己的那一份])
})
