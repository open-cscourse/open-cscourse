// 第 0 步：信号从产生到送达走的那条路。左边是三类来源，中间是内核为每个进程存的
// 两个位向量，右边是送达时可以采取的四种动作。括号里的信号号与编码由 ../code/s0.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 三类来源
  unit(draw, (0, 3.4), (3.0, 4.3), tiny[硬件异常：除零 8、\ 越界访问 11、非法指令 4])
  unit(draw, (0, 2.25), (3.0, 3.15), tiny[终端上的按键：\ Ctrl-C 送 2，Ctrl-Z 送 20])
  unit(draw, (0, 1.1), (3.0, 2.0), tiny[别的进程的 kill、killpg，\ 以及内核自己的 SIGCHLD])
  // 内核里的两个位向量
  unit(draw, (3.9, 1.6), (6.4, 3.8), tiny[*内核*\ \ 待处理位向量\ pending\ \ 屏蔽位向量\ blocked],
    new: true)
  for y in (3.85, 2.7, 1.55) {
    line((3.0, y), (3.9, 2.7), stroke: 0.9pt + accent, mark: arrow(accent))
  }
  // 返回用户态时的检查
  unit(draw, (7.2, 2.0), (9.4, 3.4), tiny[每次从内核返回\ 用户态之前，取\ pending 里未被\ blocked
    的最小\ 一位送达], new: true)
  line((6.4, 2.7), (7.2, 2.7), stroke: 0.9pt + accent, mark: arrow(accent))
  // 四种默认动作
  let acts = (
    tiny[终止：SIGTERM 15，\ shell 看到 143],
    tiny[终止并转储：SIGQUIT 3，\ shell 看到 131，留下 core],
    tiny[忽略：SIGCHLD 17、\ SIGURG 23],
    tiny[暂停与继续：\ SIGSTOP 19 与 SIGCONT 18],
  )
  for (i, body) in acts.enumerate() {
    let y = 4.3 - i * 0.84
    unit(draw, (10.2, y - 0.68), (13.6, y), body)
  }
  line((9.4, 2.7), (10.2, 2.7), stroke: 0.9pt + accent, mark: arrow(accent))
  content((9.8, 2.78), anchor: "south", tiny(text(fill: accent)[默认]))
  content((0, 0.75), anchor: "north-west", box(width: 13.4cm, small[
    被信号终止的进程，shell 看到的退出状态是 128 加上信号号。默认的 core 上限是 0，
    把它放开之后，终止与终止并转储这两类才区分得开。]))
})
