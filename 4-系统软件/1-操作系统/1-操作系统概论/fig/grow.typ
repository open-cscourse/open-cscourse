// 系统调用接口五十年的生长。蓝色的数字都是在原始代码或本机头文件里数出来的。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let rows = (
    ("1970 年 PDP-7 UNIX", 2, [两个进程，一个终端一个，没有 `fork`]),
    ("1971 年 第一版 UNIX", 34, [分发表里 34 个入口，其中几个用于出错与中断]),
    ("1975 年 第六版 UNIX", 43, [`sysent` 表 64 格，43 格有处理函数，共 9180 行]),
    ("1991 年 Linux 0.01", 67, [`sys_call_table` 67 项，共 9877 行]),
    ("2026 年 本机 Linux 6.12", 375, [头文件里定义了 375 个号，最大的一个是 462]),
  )
  let x0 = 6.4
  let scale = 5.6 / 375
  for (k, (nm, n, note)) in rows.enumerate() {
    let y = 4.0 - k * 0.82
    content((0, y + 0.42), anchor: "west", small(nm))
    content((0, y + 0.08), anchor: "west", box(width: 6.2cm, text(size: 6.2pt, note)))
    let w = calc.max(n * scale, 0.05)
    rect((x0, y), (x0 + w, y + 0.5), radius: 0.04, stroke: 0.7pt + accent, fill: accent.lighten(85%))
    content((x0 + w + 0.15, y + 0.25), anchor: "west", small(text(fill: accent)[#n]))
  }
  content((0, 0.3), anchor: "west",
    small[号码只增不减：删掉一个号就会让所有用到它的旧程序失效，所以老接口留在原地，新接口取新号。])
})
