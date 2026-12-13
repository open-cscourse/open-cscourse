// 第 5 步：同一组系统调用怎样落到四类对象上。前三层在“文件系统接口与实现”小节里已经做过，
// 这里画成灰色；蓝色是这一步新出现的那张操作函数表，以及挂在它下面的四种实现。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(accent)
  let gr = arrow(ink)
  unit(draw, (0, 4.6), (13.0, 5.3), [用户程序：`open` `read` `write` `lseek` `close` `ioctl`])
  unit(draw, (0, 3.5), (3.9, 4.2), [进程的描述符表])
  unit(draw, (4.5, 3.5), (8.4, 4.2), [打开文件记录：偏移与标志])
  unit(draw, (9.0, 3.5), (13.0, 4.2), [索引节点：类型、大小、权限])
  line((6.5, 4.6), (6.5, 4.2), stroke: 1pt + ink, mark: gr)
  line((3.9, 3.85), (4.5, 3.85), stroke: 0.8pt + ink, mark: gr)
  line((8.4, 3.85), (9.0, 3.85), stroke: 0.8pt + ink, mark: gr)
  unit(draw, (2.0, 2.3), (11.0, 3.0),
    [操作函数表 `f_op`：`read`、`write`、`llseek`、`ioctl` 各是一个函数指针], new: true)
  line((6.5, 3.5), (6.5, 3.0), stroke: 1pt + accent, mark: ar)
  let impls = (
    [ext4\ #small[普通文件\ 按索引节点找块]],
    [字符设备驱动\ #small[设备文件\ 按主次设备号找驱动]],
    [管道\ #small[内存里的环形缓冲\ `lseek` 返回 ESPIPE]],
    [procfs\ #small[伪文件\ 读的那一刻才算出内容]],
  )
  for (i, body) in impls.enumerate() {
    let x = 0.1 + i * 3.3
    unit(draw, (x, 0.5), (x + 3.1, 1.7), body, new: true)
    line((2.6 + i * 2.6, 2.3), (x + 1.55, 1.7), stroke: 0.8pt + accent, mark: ar)
  }
  content((0, 0.2), anchor: "north-west", small[
    实测同一组调用落在四类对象上的结果：普通文件的 `read` 返回 16、`lseek` 返回 16，`/dev/zero` 返回 64 与 0，\
    管道返回 5 而 `lseek` 失败，`/proc/uptime` 返回 22 与 22。])
})
