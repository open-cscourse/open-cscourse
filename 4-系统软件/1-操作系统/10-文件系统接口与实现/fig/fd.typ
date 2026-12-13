// 第 0 步：描述符表、打开文件记录表与 inode 表这三层。蓝色是 dup 出来的那一项，
// 它与被复制的那一项指向同一条打开文件记录，因此共享偏移。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(ink)
  let ab = arrow(accent)
  // 第一层：进程自己的描述符表
  content((1.5, 5.4), small[进程的描述符表])
  unit(draw, (0.3, 4.4), (2.7, 4.9), small[3])
  unit(draw, (0.3, 3.7), (2.7, 4.2), small[5（dup 3 得来）], new: true)
  unit(draw, (0.3, 3.0), (2.7, 3.5), small[4])
  // 第二层：全系统的打开文件记录表
  content((5.4, 5.4), small[打开文件记录表])
  unit(draw, (3.9, 4.0), (6.9, 4.9), small[偏移 6\ 只读])
  unit(draw, (3.9, 2.9), (6.9, 3.6), small[偏移 3\ 只读])
  // 第三层：inode
  content((9.6, 5.4), small[inode 表（文件本身）])
  unit(draw, (8.1, 3.3), (11.1, 4.5), small[1049245 号 inode\ 类型、权限、大小\ 链接数、块号])
  line((2.7, 4.65), (3.9, 4.6), stroke: 0.9pt + ink, mark: ar)
  line((2.7, 3.95), (3.9, 4.3), stroke: 1pt + accent, mark: ab)
  line((2.7, 3.25), (3.9, 3.25), stroke: 0.9pt + ink, mark: ar)
  line((6.9, 4.45), (8.1, 4.1), stroke: 0.9pt + ink, mark: ar)
  line((6.9, 3.25), (8.1, 3.6), stroke: 0.9pt + ink, mark: ar)
  content((0.3, 2.4), anchor: "north-west", small[
    两次 open 得到描述符 3 和 4，各自挂在一条自己的打开文件记录上，偏移互不相干；\
    dup 得到的描述符 5 与 3 指向同一条记录，读一个会把另一个的偏移也推着往前走。])
})
