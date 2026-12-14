// 第 5 步：发布方先把数据写好再举旗，订阅方看见旗子就去读数据。上半是四种写法的实测，
// 下半是同一段发布代码在三种内存序下编出来的 x86-64 指令。数据取自 ../code/b5.c。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let rows = (
    ([普通变量], [0], [0（写入之前的旧值）], [等待被整个删掉], warn),
    ([加 volatile], [2.5 亿], [42], [挡住了提取，但不是同步操作], ink),
    ([加编译器屏障], [2.4 亿], [42], [每一轮重新读，仅约束编译器], ink),
    ([原子变量，获取释放], [2.4 亿], [42], [标准保证读得到写], good),
  )
  let y0 = 4.1
  content((1.3, y0 + 0.72), anchor: "south", small[等待的写法])
  content((4.5, y0 + 0.72), anchor: "south", small[空转了多少圈])
  content((7.6, y0 + 0.72), anchor: "south", small[读到的数据])
  content((10.9, y0 + 0.72), anchor: "south", small[这一侧挡住了谁])
  for (i, r) in rows.enumerate() {
    let (a, b, c, d, col) = r
    let y = y0 - i * 0.62
    box_(draw, (0.0, y - 0.23), (2.6, y + 0.23), tiny(a), col: col)
    box_(draw, (2.9, y - 0.23), (6.1, y + 0.23), tiny(b), col: col)
    box_(draw, (6.4, y - 0.23), (8.8, y + 0.23), tiny(c), col: col)
    box_(draw, (9.1, y - 0.23), (12.7, y + 0.23), tiny(d), col: col)
  }
  let y1 = 1.1
  content((0.0, y1 + 0.62), anchor: "west", small[
    同一段“先写 payload 再把 ready 置一”的发布代码，在 x86-64 上编出来的指令])
  let gen = (
    ([宽松序], [`movl $1, ready` 加一条写 payload，共两条], accent),
    ([释放序], [同样的 `movl $1, ready`，但前面那次写 payload 不能删，共三条], accent),
    ([顺序一致序], [写 ready 换成 `xchgl`，这才是一条带锁前缀的指令], good),
  )
  for (i, g) in gen.enumerate() {
    let (a, b, col) = g
    let y = y1 - i * 0.56
    box_(draw, (0.0, y - 0.21), (2.0, y + 0.21), tiny(a), col: col)
    box_(draw, (2.3, y - 0.21), (10.2, y + 0.21), tiny(b), col: col)
  }
  content((0.0, y1 - 3 * 0.56 - 0.05), anchor: "north-west", small[
    宽松序与释放序在这台机器上生成的访存指令一模一样，差别只在编译器被允许做什么：\
    宽松序下那次先写 payload 是死存储，可以删；释放序下不行，因为另一条线程可能在\
    获取 ready 之后读它。])
})
