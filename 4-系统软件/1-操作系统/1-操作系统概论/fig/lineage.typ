// UNIX 的谱系。实线是代码上的继承，虚线是只继承接口或思路而代码另写。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let node(x, y, w, body, kind) = {
    let c = if kind == "new" { accent } else if kind == "warn" { warn } else { ink }
    rect((x, y), (x + w, y + 0.5), radius: 0.06, stroke: 0.7pt + c,
      fill: if kind == "new" { accent.lighten(88%) } else if kind == "warn" { warn.lighten(93%) } else { grey })
    content((x + w / 2, y + 0.25), small(text(fill: c, body)))
  }
  let link(a, b, c, dash) = line(a, b, stroke: (paint: c, thickness: 0.7pt, dash: dash), mark: arrow(c))

  // 第一列：贝尔实验室的主干
  node(0, 4.5, 2.6, [Multics 1965], "warn")
  node(0, 3.6, 2.6, [PDP-7 UNIX 1970], "none")
  node(0, 2.7, 2.6, [第一版 1971], "none")
  node(0, 1.8, 2.6, [第六版 1975], "none")
  node(0, 0.9, 2.6, [第七版 1979], "none")
  link((1.3, 4.5), (1.3, 4.14), warn, (3pt, 2pt))
  content((1.45, 4.32), anchor: "west", small(text(fill: warn)[贝尔实验室退出项目，反其道做一个小的]))
  for y in (3.6, 2.7, 1.8) { link((1.3, y), (1.3, y - 0.36), ink, none) }

  // 第二列
  node(3.5, 3.6, 2.6, [MINIX 1987], "none")
  node(3.5, 2.7, 2.6, [System V 1983], "none")
  node(3.5, 1.8, 2.6, [1BSD 1978], "none")
  node(3.5, 0.9, 2.6, [4.2BSD 1983], "none")
  link((2.6, 1.2), (3.5, 3.7), ink, (3pt, 2pt))
  link((2.6, 1.1), (3.5, 2.9), ink, none)
  link((2.6, 1.15), (3.5, 2.0), ink, none)
  link((4.8, 1.8), (4.8, 1.44), ink, none)

  // 第三列
  node(7.0, 4.5, 3.0, [Windows NT 1993], "none")
  node(7.0, 3.6, 3.0, [Linux 0.01 1991], "new")
  node(7.0, 0.9, 3.0, [4.4BSD-Lite 1994], "none")
  link((6.1, 3.85), (7.0, 3.85), ink, (3pt, 2pt))
  link((6.1, 1.15), (7.0, 1.15), ink, none)

  // 第四列
  node(10.9, 2.7, 3.6, [Plan 9 1990，同一批人的后继实验], "none")
  node(10.9, 1.8, 3.6, [FreeBSD、NetBSD、OpenBSD], "none")
  node(10.9, 0.9, 3.6, [macOS 的 BSD 层架在 Mach 上], "none")
  link((10.0, 1.2), (10.9, 1.9), ink, none)
  link((10.0, 1.12), (10.9, 1.12), ink, none)

  // POSIX
  rect((3.5, 0.0), (14.5, 0.5), radius: 0.06, stroke: 0.8pt + accent, fill: accent.lighten(88%))
  content((9.0, 0.25),
    small(text(fill: accent)[POSIX 自 1988 年起把这组接口写成标准，今天是 IEEE Std 1003.1-2024，系统接口卷 700 页]))
  link((8.5, 0.9), (8.5, 0.54), accent, (2pt, 2pt))
  for p in (((10.0, 3.85), (10.45, 3.85), (10.45, 0.54)), ((6.1, 2.95), (6.5, 2.95), (6.5, 0.54))) {
    line(..p.slice(0, 2), stroke: (paint: accent, thickness: 0.7pt, dash: (2pt, 2pt)))
    link(p.at(1), p.at(2), accent, (2pt, 2pt))
  }
})
