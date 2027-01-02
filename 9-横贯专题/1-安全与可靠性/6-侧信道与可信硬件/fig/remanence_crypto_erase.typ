// 存储介质数据残留机理：DRAM 冷启动攻击与 NAND 闪存密码学擦除
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 4.25), (17.8, 7.85), radius: 0.14, fill: slate_bg, stroke: 0.75pt + orange)
  content((8.9, 7.4), anchor: "center", text(fill: orange)[DRAM 冷启动电荷残留与硬件内存加密])

  boxnode(draw, (0.4, 4.65), (5.5, 6.85),
    small(text(fill: orange)[低温断电电荷残留\ -50 °C 断电数分钟\ 仍存逾 99% 比特]),
    bg: orange_bg, c: orange)
  line((5.5, 5.75), (6.25, 5.75), stroke: 0.85pt + orange, mark: arrow(orange))

  boxnode(draw, (6.25, 4.65), (11.4, 6.85),
    small(text(fill: redc)[物理转储还原密钥\ 换插或冷启镜像内存\ 借轮密钥冗余纠错]),
    bg: red_bg, c: redc)
  line((11.4, 5.75), (12.15, 5.75), stroke: 0.85pt + green, mark: arrow(green))

  boxnode(draw, (12.15, 4.65), (17.4, 6.85),
    small(text(fill: green)[硬件总线加密\ TME / SME 恒存密文\ 片内密钥掉电清零]),
    bg: green_bg, c: green)

  rect((0, 0.0), (17.8, 3.75), radius: 0.14, fill: slate_bg, stroke: 0.75pt + blue)
  content((8.9, 3.3), anchor: "center", text(fill: blue)[NAND FTL 异地更新残留与密码学擦除])

  boxnode(draw, (0.4, 0.4), (5.5, 2.75),
    small(text(fill: redc)[逻辑覆写留明文\ 全零写向新页 P1\ 旧页 P0 滞留可读]),
    bg: red_bg, c: redc)
  line((5.5, 1.58), (6.25, 1.58), stroke: 0.85pt + slate, mark: arrow(slate))

  boxnode(draw, (6.25, 0.4), (11.4, 2.75),
    small(text(fill: blue)[自加密盘实时加密\ AES-256-XTS 落盘\ 所有旧页均存密文]),
    bg: blue_bg, c: blue)
  line((11.4, 1.58), (12.15, 1.58), stroke: 0.85pt + green, mark: arrow(green))

  boxnode(draw, (12.15, 0.4), (17.4, 2.75),
    small(text(fill: green)[密码学擦除作废\ 销毁 32 B 主钥 MEK\ 全盘残留毫秒失效]),
    bg: green_bg, c: green)
})
