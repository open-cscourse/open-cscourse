// 9.1.2 返回导向编程（ROP）小配件链式执行机理与多层纵深内存防护对照图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.96

  // 上半部外框 NX 开启后的 ROP 小配件链式接力机理
  rect((0, 3.16), (W, 6.56), radius: 0.12, fill: grey.lighten(55%), stroke: 0.7pt + ink.lighten(40%))
  content((W / 2, 6.26), anchor: "center", [*写异或执行（`NX`）开启后的返回导向编程（ROP）小配件链式接力*])

  // 左区 数据栈（RW-, NX=1）
  content((2.76, 5.88), anchor: "center", tiny(text(fill: warn)[*伪造数据栈帧（页权限 `RW-`，`NX=1` 不可取指）*]))
  unit(draw, (0.22, 5.14), (5.30, 5.66),
    tiny[栈槽 3　`0x7f803890`（小配件 3 地址）],
    bg: warn.lighten(91%), c: warn)
  unit(draw, (0.22, 4.56), (5.30, 5.08),
    tiny[栈槽 2　立即数 `0x3b` 与小配件 2 地址],
    bg: white, c: warn)
  unit(draw, (0.22, 3.98), (5.30, 4.50),
    tiny[栈槽 1　参数址 `0x7f809a00`（`"/bin/sh"`）],
    bg: white, c: warn)
  unit(draw, (0.22, 3.36), (5.30, 3.92),
    tiny[*覆写 `saved RIP`*　`0x7f801020`（小配件 1）],
    bg: warn.lighten(86%), c: warn, w: 0.95pt)

  // RSP 上移虚拟程序计数器提示
  line((5.54, 3.55), (5.54, 5.45), stroke: 0.9pt + warn, mark: arrow(warn))
  content((6.24, 4.52), anchor: "center", align(center, tiny(text(fill: warn)[`RSP` 随 `ret`\ 逐槽上移\ 充当虚拟\ 程序计数器])))

  // 右区 共享库现成代码段（R-X, NX=0）
  content((10.42, 5.88), anchor: "center", tiny(text(fill: accent)[*共享库既有代码段（页权限 `R-X`，`NX=0` 合法可执行）*]))
  unit(draw, (7.08, 5.04), (13.76, 5.66),
    tiny[*小配件 3（`0x7f803890`）* `syscall ; ret` 陷入内核],
    new: true)
  unit(draw, (7.08, 4.20), (13.76, 4.82),
    tiny[*小配件 2（`0x7f802450`）* `pop rax ; ret` 装调用号],
    new: true)
  unit(draw, (7.08, 3.36), (13.76, 3.98),
    tiny[*小配件 1（`0x7f801020`）* `pop rdi ; ret` 弹首参数],
    new: true)

  // 栈槽指向小配件的接力箭头
  line((5.30, 3.64), (7.06, 3.64), stroke: 0.85pt + accent, mark: arrow(accent))
  line((6.96, 3.88), (6.96, 4.46), (7.08, 4.46), stroke: 0.75pt + accent, mark: arrow(accent))
  line((6.96, 4.72), (6.96, 5.30), (7.08, 5.30), stroke: 0.75pt + accent, mark: arrow(accent))

  // 下半部 四类纵深内存防护层并排对照
  rect((0, 0.08), (W, 2.98), radius: 0.12, fill: grey.lighten(55%), stroke: 0.7pt + ink.lighten(40%))
  content((W / 2, 2.72), anchor: "center", [*多层纵深内存防护的拦截层次与残余突破面演进*])

  let cw = 3.24
  let cg = 0.20
  let x0 = 0.20
  let layers = (
    (0, [*1. 栈金丝雀哨兵*],
      [返回址前插每进程随机值\ 函数返回前异或核对哨兵\ 挡连续覆盖，漏定点覆写],
      white, ink),
    (1, [*2. 写异或执行（`NX`）*],
      [硬件页表位禁止栈堆取指\ 彻底终结直接机器码注入\ 被 ROP 代码复用所绕过],
      accent.lighten(91%), accent),
    (2, [*3. 地址空间随机化*],
      [加载期随机化栈堆库基址\ 32 位熵低易被暴力碰撞\ 64 位高熵怕单次指针泄露],
      gold.lighten(91%), gold.darken(10%)),
    (3, [*4. 控制流与安全语言*],
      [前向 CFI 校验间接调用集\ 硬件影子栈或 PAC 护返回\ Rust 编译期根治内存错误],
      safe.lighten(91%), safe),
  )

  for (idx, title, desc, bgc, stc) in layers {
    let lx = x0 + idx * (cw + cg)
    unit(draw, (lx, 0.22), (lx + cw, 2.46),
      [#small(text(fill: stc)[#title])\ #v(2pt) #tiny[#desc]],
      bg: bgc, c: stc, w: 0.85pt)
  }
})
