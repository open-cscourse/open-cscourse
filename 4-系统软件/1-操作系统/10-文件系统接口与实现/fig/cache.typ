// 第 5 步：块读写下面垫上一层缓冲区缓存，再给共享的位图块加一把锁。
// 蓝色是这一步新加的缓存层，红色是不加锁时两个线程读到同一个空闲位的那条路径。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(ink)
  let ab = arrow(accent)
  let aw = arrow(warn)
  unit(draw, (0.0, 4.2), (2.4, 5.0), tiny[文件系统\ 读写一个块])
  unit(draw, (3.3, 3.5), (7.5, 5.6), tiny[], new: true, bg: accent.lighten(95%))
  content((5.4, 5.4), tiny(text(fill: accent)[缓冲区缓存]))
  for i in range(4) {
    cell(draw, 3.6 + i * 0.95, 4.3, 0.9, 0.75,
      tiny(if i == 0 { [块 100\ 干净] } else if i == 1 { [块 2\ 脏] } else if i == 2 {
        [块 3\ 脏] } else { [空] }), col: accent, bg: accent.lighten(85%))
  }
  content((5.4, 3.95), tiny[按块号查找，按最近最少使用替换])
  unit(draw, (9.8, 4.2), (12.2, 5.0), tiny[镜像文件\ 真正的读写])
  line((2.4, 4.75), (3.3, 4.75), stroke: 0.9pt + accent, mark: ab)
  line((7.5, 4.9), (9.8, 4.9), stroke: 0.9pt + ink, mark: ar)
  content((8.65, 4.95), anchor: "south", tiny[未命中才读])
  line((9.8, 4.35), (7.5, 4.35), stroke: 0.9pt + ink, mark: ar)
  content((8.65, 4.3), anchor: "north", tiny[脏块被挤掉或冲刷时才写])
  // 并发
  unit(draw, (0.0, 2.0), (1.8, 2.8), tiny[线程 1])
  unit(draw, (0.0, 1.0), (1.8, 1.8), tiny[线程 2])
  cell(draw, 3.6, 1.45, 0.95, 0.9, tiny[块位图\ 的副本], col: accent, bg: accent.lighten(85%))
  line((1.8, 2.4), (3.0, 2.4), (3.0, 1.9), (3.6, 1.9), stroke: 0.9pt + warn, mark: aw)
  line((1.8, 1.4), (3.0, 1.4), (3.0, 1.9), (3.6, 1.9), stroke: 0.9pt + warn, mark: aw)
  content((4.8, 1.9), anchor: "west", tiny(text(fill: warn)[
    两边都先读出位图、各自挑中同一位、再各自写回，\
    于是同一个块被分给两个文件，实测 800 次分配里重合数百次。]))
  content((4.8, 1.0), anchor: "west", tiny[
    把“读位图、挑一位、写回”整段放进一把锁里，重合降到零。])
})
