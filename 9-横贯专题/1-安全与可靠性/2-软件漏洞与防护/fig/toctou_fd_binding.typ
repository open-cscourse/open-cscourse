#import "common.typ": *
#show: page_setup

#canvas(length: 0.78cm, {
  import draw: *

  // 上排：脆弱两步路径调用
  content((8.8, 6.0), text(weight: "bold", fill: orange_s)[脆弱两步路径调用 (重复解析可变目录项)])
  rbox(draw, (0.3, 4.0), (5.3, 5.4), [`access("/tmp/log")`\ 校验普通用户属主通过], fill: blue_bg, stroke_c: blue_s)
  line((5.3, 4.7), (6.1, 4.7), stroke: 1.1pt + orange_s, mark: arr(orange_s))
  rbox(draw, (6.1, 4.0), (11.5, 5.4), [竞态窗口原子替换目录项\ 软链指向 `/etc/shadow`], fill: orange_bg, stroke_c: orange_s)
  line((11.5, 4.7), (12.3, 4.7), stroke: 1.1pt + orange_s, mark: arr(orange_s))
  rbox(draw, (12.3, 4.0), (17.3, 5.4), [特权 `open("/tmp/log")`\ 误覆写系统口令 `inode 1`], fill: orange_bg, stroke_c: orange_s)

  // 下排：无跟随单次打开句柄绑定
  content((8.8, 2.9), text(weight: "bold", fill: green_s)[无跟随单次打开 (文件描述符锁定唯一索引节点)])
  rbox(draw, (0.3, 0.8), (5.3, 2.2), [`open` 加 `O_NOFOLLOW`\ 拒止软链并返回句柄 `fd`], fill: green_bg, stroke_c: green_s)
  line((5.3, 1.5), (6.1, 1.5), stroke: 1.1pt + green_s, mark: arr(green_s))
  rbox(draw, (6.1, 0.8), (11.5, 2.2), [`fstat(fd)` 核验属主\ 直接读取已绑定 `inode 101`], fill: green_bg, stroke_c: green_s)
  line((11.5, 1.5), (12.3, 1.5), stroke: 1.1pt + green_s, mark: arr(green_s))
  rbox(draw, (12.3, 0.8), (17.3, 2.2), [`write(fd)` 安全落盘\ 中途路径改名不影响 `fd`], fill: green_bg, stroke_c: green_s)
})
