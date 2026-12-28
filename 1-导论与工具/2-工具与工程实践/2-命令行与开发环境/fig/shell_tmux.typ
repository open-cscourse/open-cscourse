// 1.2.2 防御式 Shell 严格模式闸门与 tmux 持久终端复用会话对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏（宽 6.85，内部框宽 6.25 -> tiny 每行最多 22 字）
  rect((0, 0.10), (6.85, 6.45), radius: 0.12, fill: grey.lighten(60%), stroke: 0.75pt + ink)
  content((3.42, 6.15), anchor: "center", small(text(fill: accent)[*防御式 Shell 脚本严格模式闸门*]))

  unit(draw, (0.30, 4.45), (6.55, 5.82),
    align(center)[*默认宽松执行隐患*\
      #tiny[未定义变量静默展开为空串，易拼出危险删除路径] \
      #tiny[管道上游报错被下游掩盖，带病继续执行后续步骤]],
    bg: warn.lighten(92%), c: warn)

  line((3.42, 4.45), (3.42, 3.98), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (0.30, 1.75), (6.55, 3.95),
    align(center)[*工业级防御头 `set -euo pipefail`*\
      #tiny[`-e` 任一受检命令返回非零退出码立即中止脚本] \
      #tiny[`-u` 引用未赋值变量当场报错拒绝展开空串] \
      #tiny[`-o pipefail` 取管道首个非零码作为整条状态] \
      #tiny[`"${DIR:?}"` 双引号防空白分词并强制校验非空]],
    new: true, w: 0.9pt)

  line((3.42, 1.75), (3.42, 1.28), stroke: 0.85pt + okc, mark: arrow(okc))

  unit(draw, (0.30, 0.25), (6.55, 1.25),
    align(center)[*故障尽早熔断*\
      #tiny[前置异常在波及清理或覆盖写入前安全停机]],
    bg: okc.lighten(90%), c: okc)

  // 右栏（宽 6.85，左右子框宽 2.95 -> tiny 每行最多 10 字）
  rect((7.35, 0.10), (14.20, 6.45), radius: 0.12, fill: white, stroke: 0.75pt + accent)
  content((10.77, 6.15), anchor: "center", small(text(fill: accent)[*进程信号与 `tmux` 持久终端复用架构*]))

  unit(draw, (7.60, 4.25), (10.60, 5.82),
    align(center)[*裸 SSH 直连*\
      #tiny[无线网闪断或休眠 \ 触发挂断 `SIGHUP` \ 长耗时任务当场夭折]],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (10.95, 4.25), (13.95, 5.82),
    align(center)[*信号分级语义*\
      #tiny[`SIGINT` 键盘中断 \ `SIGTERM` 优雅退出 \ `SIGKILL` 强制终止]],
    new: false)

  unit(draw, (7.60, 2.55), (10.35, 3.85),
    align(center)[*SSH 客户端*\
      #tiny[`detach` 主动脱离 \ `attach` 重连恢复]],
    new: false)

  unit(draw, (10.95, 1.50), (13.95, 3.95),
    align(center)[*`tmux server`*\
      #tiny[常驻远端独立守护 \ 托管伪终端与面板 \ 面板 1 多核编译 \ 面板 2 设备监控]],
    new: true, w: 0.9pt)

  line((10.35, 3.20), (10.95, 3.20), stroke: (paint: accent, thickness: 0.85pt, dash: "dashed"), mark: arrow(accent))
  content((8.98, 1.95), anchor: "center",
    align(center)[#tiny[断网仅解绑前端视图 \ 后台进程组零中断]])

  unit(draw, (7.60, 0.25), (13.95, 1.25),
    align(center)[*会话与连接解耦*\
      #tiny[守护进程接管伪终端，保障编译与训练跨闪断续跑]],
    bg: okc.lighten(90%), c: okc)
})
