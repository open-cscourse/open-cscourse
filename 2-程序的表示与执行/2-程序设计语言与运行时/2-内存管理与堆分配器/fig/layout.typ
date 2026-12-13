// 第 0 步：一个进程里各区域的地址范围，数值由 ../code/layout.c 在这台机器上实测。
// 蓝色是本小节要管的两处，堆由分配器切分，栈由编译器生成的代码伸缩。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let w = 4.4
  let rows = (
    (0.0, [`r-xp`　代码], false, [`main` 在 `0x5609…0f0`，4 KiB 的只读可执行映射]),
    (0.8, [`r--p`　只读数据], false, [字符串字面量与 `const` 全局量，写它就是段错误]),
    (1.6, [`rw-p`　已初始化数据], false, [有初值的全局与静态变量，由装载器从文件映射进来]),
    (2.4, [`rw-p`　未初始化数据], false, [无初值的全局与静态变量，匿名映射，启动时清零]),
    (3.2, [\[heap\]　堆], true, [实测 131 KiB，由 `brk` 向高地址扩，本小节切分的就是它]),
    (4.8, [匿名映射区], false, [共享库，以及超过 128 KiB 的大请求各自的映射]),
    (5.6, [\[stack\]　栈], true, [实测 132 KiB，函数进入时伸、返回时缩，向低地址长]),
  )
  for (y, name, hot, note) in rows {
    unit(draw, (0, y), (w, y + 0.62), small(name), new: hot)
    content((w + 0.25, y + 0.31), anchor: "west", tiny(note))
  }
  // 堆与匿名映射区之间那段空白
  line((w / 2, 3.86), (w / 2, 4.74), stroke: (dash: "dotted", paint: ink))
  content((w / 2 + 0.15, 4.3), anchor: "west", tiny[实测相距约 42 TiB，每次运行都不同])
  // 两个方向箭头
  line((w + 0.05, 3.2), (w + 0.05, 3.86), stroke: 0.9pt + accent, mark: arrow(accent))
  line((w + 0.05, 6.22), (w + 0.05, 5.6), stroke: 0.9pt + accent, mark: arrow(accent))
  content((-0.15, 0.31), anchor: "east", tiny[低地址])
  content((-0.15, 5.91), anchor: "east", tiny[高地址])
})
