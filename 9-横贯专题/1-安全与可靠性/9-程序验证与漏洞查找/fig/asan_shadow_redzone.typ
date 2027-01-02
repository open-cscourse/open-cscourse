// 地址消毒器（ASan）1/8 比例影子内存映射、红区布局与快速拦截逻辑
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 8.4), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 7.95), anchor: "center", text(fill: ink)[地址消毒器（ASan）1/8 影子内存与红区拦截（`malloc(13)`）])

  content((0.5, 7.32), anchor: "west", tiny(text(fill: slate)[应用内存（8 字节对齐）]))

  // 应用内存 5 格
  boxnode(draw, (0.5, 5.65), (3.82, 7.05),
    small(text(fill: redc)[左红区 8 B\ 禁止读写]),
    bg: red_bg, c: redc)
  boxnode(draw, (3.82, 5.65), (7.14, 7.05),
    small(text(fill: green)[合法载荷 8 B\ `p[0..7]`]),
    bg: green_bg, c: green)
  boxnode(draw, (7.14, 5.65), (10.46, 7.05),
    small(text(fill: orange)[`p[8..12]` 合法\ `p[13..15]` 尾红区]),
    bg: orange_bg, c: orange)
  boxnode(draw, (10.46, 5.65), (13.78, 7.05),
    small(text(fill: redc)[右红区 8 B\ 禁止读写]),
    bg: red_bg, c: redc)
  boxnode(draw, (13.78, 5.65), (17.1, 7.05),
    small(text(fill: redc)[隔离区已释放\ 拦截 UAF]),
    bg: red_bg, c: redc)

  // 右移映射横幅与短箭头（不穿过文字）
  content((8.8, 5.22), anchor: "center", tiny(text(fill: blue)[每 8 B 右移映射 1 影子字节：`ShadowAddr = (Addr >> 3) + Offset`]))
  for cx in (2.16, 5.48, 8.80, 12.12, 15.44) {
    line((cx, 4.92), (cx, 4.35), stroke: 0.8pt + blue, mark: arrow(blue))
  }

  // 影子内存 5 格
  boxnode(draw, (0.5, 3.0), (3.82, 4.32),
    small(text(fill: redc)[`s = -1`\ 红区 `0xFA`]),
    bg: red_bg, c: redc)
  boxnode(draw, (3.82, 3.0), (7.14, 4.32),
    small(text(fill: green)[`s = 0`\ 全 8 B 合法]),
    bg: green_bg, c: green)
  boxnode(draw, (7.14, 3.0), (10.46, 4.32),
    small(text(fill: orange)[`s = 5`\ 前 5 B 合法]),
    bg: orange_bg, c: orange)
  boxnode(draw, (10.46, 3.0), (13.78, 4.32),
    small(text(fill: redc)[`s = -1`\ 红区 `0xFA`]),
    bg: red_bg, c: redc)
  boxnode(draw, (13.78, 3.0), (17.1, 4.32),
    small(text(fill: redc)[`s = -2`\ 已释放 `0xFD`]),
    bg: red_bg, c: redc)

  // 底部拦截判据与消毒器家族
  boxnode(draw, (0.5, 0.45), (10.2, 2.5),
    small(text(fill: blue)[快速核查：`if (s != 0 && (a & 7) >= s)`\ 写 `p[13]` 时 `5 >= 5` 即刻报错；约 2 倍耗时零漏报]),
    bg: blue_bg, c: blue)

  boxnode(draw, (10.7, 0.45), (17.1, 2.5),
    small(text(fill: ink)[协同消毒器家族\ UBSan 查溢出\ TSan 查竞争 · MSan 查脏读]),
    bg: white, c: slate)
})
