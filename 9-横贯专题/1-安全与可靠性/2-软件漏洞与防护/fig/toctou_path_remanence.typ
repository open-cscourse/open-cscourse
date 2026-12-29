// 9.1.2 检查时与使用时竞态（TOCTOU）、路径跨通道注入与残留数据暴露机理图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.96

  // 左侧面板 TOCTOU 时间窗口竞态对比文件描述符原子绑定
  rect((0, 0.08), (7.26, 6.56), radius: 0.12, fill: grey.lighten(55%), stroke: 0.7pt + ink.lighten(40%))
  content((3.63, 6.26), anchor: "center", [*TOCTOU 符号链接竞态对比文件句柄原子绑定*])

  content((3.63, 5.88), anchor: "center", tiny(text(fill: warn)[*脆弱模式　两次按路径字符串解析留出竞态时间窗*]))
  unit(draw, (0.24, 5.02), (7.02, 5.68),
    tiny[$t_1$ 检查阶段　特权进程调用 `access("/tmp/log", W_OK)`\ 校验普通文件属主通过],
    bg: white, c: ink)
  line((3.63, 5.02), (3.63, 4.78), stroke: 0.85pt + warn, mark: arrow(warn))
  unit(draw, (0.24, 4.02), (7.02, 4.76),
    tiny(text(fill: warn)[*$Delta t$ 竞态攻击窗口*　攻击者原子重命名 `/tmp/log`\ 替换为指向 `/etc/shadow` 的符号链接]),
    bg: warn.lighten(89%), c: warn, w: 0.95pt)
  line((3.63, 4.02), (3.63, 3.78), stroke: 0.85pt + warn, mark: arrow(warn))
  unit(draw, (0.24, 3.08), (7.02, 3.76),
    tiny[$t_3$ 使用阶段　特权进程调 `open("/tmp/log", O_WRONLY)`\ 误以高权限打开并改写 `/etc/shadow`],
    bg: warn.lighten(93%), c: warn)

  content((3.63, 2.74), anchor: "center", tiny(text(fill: safe)[*根治准则　单次无跟随打开并全程绑定同一内核对象*]))
  unit(draw, (0.24, 1.62), (7.02, 2.52),
    [#tiny(text(fill: safe)[*1. 原子拒止末端符号链接*])\
     #tiny[`fd = open("/tmp/log", O_WRONLY | O_NOFOLLOW)`]],
    bg: safe.lighten(91%), c: safe, w: 0.85pt)
  line((3.63, 1.62), (3.63, 1.38), stroke: 0.85pt + safe, mark: arrow(safe))
  unit(draw, (0.24, 0.24), (7.02, 1.36),
    [#tiny(text(fill: safe)[*2. 依托文件描述符锁定索引节点（inode）*])\
     #tiny[后续 `fstat(fd)` 与 `write(fd)` 均锁定同一内核对象]\
     #tiny[外部目录项即便被替换亦不改变当前描述符指向]],
    bg: safe.lighten(91%), c: safe, w: 0.85pt)

  // 右侧面板 路径遍历、跨通道注入与残留数据暴露
  rect((7.44, 0.08), (W, 6.56), radius: 0.12, fill: grey.lighten(55%), stroke: 0.7pt + ink.lighten(40%))
  content((10.70, 6.26), anchor: "center", [*路径跨通道混淆防御与残留数据安全擦除*])

  unit(draw, (7.60, 4.42), (13.80, 5.96),
    [#small(text(fill: accent)[*1. 路径遍历逃逸与跨通道命令注入*])\
     #tiny[黑名单删 `../` 易被编码或软链绕过，须经 `realpath`]\
     #tiny[规范化后校验根目录前缀；SQL 与外部命令须采用]\
     #tiny[参数化预编译或无外壳参数数组隔离语法树与数据]],
    new: true)

  unit(draw, (7.60, 2.34), (13.80, 4.20),
    [#small(text(fill: gold.darken(15%))[*2. 栈帧填充洞、堆页与云存储残留泄露*])\
     #tiny[C 结构体对齐未初始化空洞、进程内复用缓冲池以及]\
     #tiny[未擦除回收的云磁盘块均会残留前序私钥或会话凭证]\
     #tiny[跨信任边界写出或内存块回收复用前须整块显式清零]],
    bg: gold.lighten(92%), c: gold.darken(10%))

  unit(draw, (7.60, 0.24), (13.80, 2.10),
    [#small(text(fill: warn)[*3. 编译器死存储消除陷阱与安全清零*])\
     #tiny[退出前对栈上密钥调普通 `memset(key, 0, 32)`]\
     #tiny[易被编译器判定为无人读取的死存储而整条删去]\
     #tiny[须调 `explicit_bzero` 或内存屏障确保物理覆写]],
    bg: warn.lighten(93%), c: warn)
})
