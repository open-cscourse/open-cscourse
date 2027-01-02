// 微结构时序侧信道的三层纵深防御体系
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 5.5), (17.8, 8.0), radius: 0.14, fill: green_bg, stroke: 0.8pt + green)
  content((2.3, 6.75), anchor: "center", align(center, text(fill: green)[密码软件层\ 常数时间]))
  boxnode(draw, (4.5, 5.85), (8.6, 7.65),
    small[禁秘密分支\ 位掩码与全长异或],
    bg: white, c: green)
  boxnode(draw, (8.95, 5.85), (13.15, 7.65),
    small[禁秘密下标\ AES-NI 或位切片],
    bg: white, c: green)
  boxnode(draw, (13.5, 5.85), (17.45, 7.65),
    small[禁变长指令\ 固定模乘代除法],
    bg: white, c: green)

  rect((0, 2.75), (17.8, 5.25), radius: 0.14, fill: blue_bg, stroke: 0.8pt + blue)
  content((2.3, 4.0), anchor: "center", align(center, text(fill: blue)[系统编译层\ 隔离缓解]))
  boxnode(draw, (4.5, 3.1), (8.6, 4.9),
    small[页表隔离 KPTI\ 剥离内核映射],
    bg: white, c: blue)
  boxnode(draw, (8.95, 3.1), (13.15, 4.9),
    small[无分支下标掩码\ Retpoline / IBRS],
    bg: white, c: blue)
  boxnode(draw, (13.5, 3.1), (17.45, 4.9),
    small[浏览器站点隔离\ 禁用 KSM 与 SMT],
    bg: white, c: blue)

  rect((0, 0.0), (17.8, 2.5), radius: 0.14, fill: orange_bg, stroke: 0.8pt + orange)
  content((2.3, 1.25), anchor: "center", align(center, text(fill: orange)[微结构硬件\ 分区随机]))
  boxnode(draw, (4.5, 0.35), (8.6, 2.15),
    small[缓存路独占划分\ Intel CAT / 着色],
    bg: white, c: orange)
  boxnode(draw, (8.95, 0.35), (13.15, 2.15),
    small[加密地址映射\ CEASER 周期轮换],
    bg: white, c: orange)
  boxnode(draw, (13.5, 0.35), (17.45, 2.15),
    small[安全推测缓冲\ 退休前隐藏修改],
    bg: white, c: orange)
})
