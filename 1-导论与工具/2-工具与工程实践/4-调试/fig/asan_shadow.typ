// 1.2.4 AddressSanitizer 8 比 1 影子内存映射与红区投毒拦截机制示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.12

  content((0, 5.88), anchor: "west", small[*应用虚拟内存布局（按 8 字节对齐槽位划分，申请 20 字节缓冲区并隔离已释放块）*])

  // 6 个 8-byte 槽位，总宽 9.30 cm，右侧放插桩校验框 4.50 cm
  let sw = 1.50
  let sgap = 0.08
  let slots = (
    (0, [左红区 \ 8 B 禁入], warn.lighten(86%), warn),
    (1, [合法载荷 \ 字节 0..7], ok_col.lighten(88%), ok_col),
    (2, [合法载荷 \ 字节 8..15], ok_col.lighten(88%), ok_col),
    (3, [尾块 4B+4B \ 16..19 合法], rgb("#FFF3BF"), rgb("#E67700")),
    (4, [右红区 \ 8 B 禁入], warn.lighten(86%), warn),
    (5, [已释放隔离块 \ 8 B 禁复用], rgb("#F3D9FA"), rgb("#862E9C")),
  )

  for (i, label, bg_c, st_c) in slots {
    let x0 = i * (sw + sgap)
    unit(draw, (x0, 4.35), (x0 + sw, 5.52),
      align(center)[#tiny(label)], bg: bg_c, c: st_c, w: 0.85pt)
    // 8:1 映射箭头
    let xm = x0 + sw / 2
    line((xm, 4.33), (xm, 3.22), stroke: 0.75pt + accent, mark: arrow(accent))
  }

  content((4.70, 3.78), anchor: "center",
    tiny(text(fill: accent)[*8 比 1 压缩映射  `ShadowAddr = (Addr >> 3) + Offset`*]))

  content((0, 2.92), anchor: "west", small[*影子内存状态字节（每 1 字节精确编码对应 8 字节应用内存的可寻址状态）*])

  let shadows = (
    (0, [`0xFA` (-1)], [左红区毒化 \ 越界即拦截], warn.lighten(86%), warn),
    (1, [`0x00` (0)], [全字节合法 \ 读写直放行], ok_col.lighten(88%), ok_col),
    (2, [`0x00` (0)], [全字节合法 \ 读写直放行], ok_col.lighten(88%), ok_col),
    (3, [`0x04` (4)], [前 4 B 合法 \ 尾部即越界], rgb("#FFF3BF"), rgb("#E67700")),
    (4, [`0xFA` (-1)], [右红区毒化 \ 越界即拦截], warn.lighten(86%), warn),
    (5, [`0xFD` (-2)], [释放块毒化 \ 防悬垂读写], rgb("#F3D9FA"), rgb("#862E9C")),
  )

  for (i, code_str, desc, bg_c, st_c) in shadows {
    let x0 = i * (sw + sgap)
    unit(draw, (x0, 1.30), (x0 + sw, 2.62),
      align(center)[#tiny[*#code_str* \ #desc]], bg: bg_c, c: st_c, w: 0.85pt)
  }

  // 右侧：编译期访存前插桩快速路径框 (x from 9.68 to 14.12, width = 4.44 cm -> max 16 chars/line)
  unit(draw, (9.68, 1.30), (W, 5.52),
    align(center)[*编译期访存前插桩*\
      #v(3pt)
      #tiny[每条读写前自动查影子字节 \
        （1）读 `s = *Shadow(Addr)` \
        （2）`s == 0` 代表整槽合法 \ 零惩罚直接放行应用访存 \
        （3）`s < 0` 立即报错中止 \ `0xFA` 报堆缓冲区越界 \ `0xFD` 报释放后再次使用 \
        （4）`s > 0` 校验槽内尾部 \ `(Addr & 7) + Size > s` \ 精准拦截未满 8 字节越界]],
    new: true, w: 0.9pt)

  // 底部总结条
  unit(draw, (0, 0.08), (W, 1.04),
    align(center)[#tiny[*隔离队列（Quarantine）配合影子投毒*，`free` 后暂缓将物理块归还常规分配池并写入 `0xFD` \ 防止新对象立即覆写原地址掩盖悬垂指针读写，并在越界发生瞬间打印访问栈、分配栈与释放栈]],
    bg: grey, c: ink, w: 0.75pt)
})
