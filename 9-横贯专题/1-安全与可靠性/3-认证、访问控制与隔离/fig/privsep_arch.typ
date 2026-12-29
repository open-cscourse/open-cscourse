// 9.1.3 特权分离双域架构：无特权沙箱工作进程池与极小特权监控核心。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧外部不可信输入
  boxnode(draw, (0.0, 1.4), (3.6, 5.2),
    [外部不可信输入 \ #v(3pt) #small[公网加密握手包 \ 跨站网页与脚本 \ 复杂媒体字形流]],
    bg: orange_f, c: orange_s)

  // 中部受限沙箱工作池（TCB 之外）
  rect((4.3, 0.4), (10.9, 6.2), radius: 0.16, fill: grey_f, stroke: (paint: blue_s, thickness: 0.9pt, dash: "dashed"))
  content((7.6, 5.75), anchor: "center", text(fill: blue_s)[无特权沙箱工作池（TCB 之外）])

  boxnode(draw, (4.7, 3.3), (10.5, 5.2),
    [预认证网络解析子进程 \ #small[空目录 `chroot` 加非特权伪账户]],
    bg: white, c: blue_s)

  boxnode(draw, (4.7, 0.9), (10.5, 2.8),
    [按站点隔离网页渲染进程 \ #small[独立硬件页表阻断同进程窃密]],
    bg: white, c: blue_s)

  line((3.6, 4.25), (4.7, 4.25), stroke: 0.85pt + orange_s, mark: arrow(orange_s))
  line((3.6, 1.85), (4.7, 1.85), stroke: 0.85pt + orange_s, mark: arrow(orange_s))

  // 右侧最小特权监控核心（TCB 内）
  rect((12.4, 0.4), (17.4, 6.2), radius: 0.16, fill: green_f.lighten(45%), stroke: 0.95pt + green_s)
  content((14.9, 5.75), anchor: "center", text(fill: green_s)[特权监控核（TCB 内）])

  boxnode(draw, (12.8, 1.2), (17.0, 5.0),
    [可审计 Monitor 主控核 \ #v(4pt) #small[独占服务器长期私钥 \ 掌管文件打开与身份切换 \ 严格校验枚举请求参数]],
    bg: white, c: green_s)

  line((10.9, 3.3), (12.8, 3.3), stroke: 0.95pt + green_s, mark: arrow(green_s))
  content((11.65, 3.95), anchor: "center", small(text(fill: green_s)[窄类型化]))
  content((11.65, 2.65), anchor: "center", small(text(fill: green_s)[IPC 仲裁]))
})
