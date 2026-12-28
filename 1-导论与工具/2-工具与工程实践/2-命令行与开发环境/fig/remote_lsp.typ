// 1.2.2 基于 SSH 密钥认证隧道的无状态远程开发与语言服务器协议（LSP）解耦架构图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左侧：本地轻薄主机（宽 4.20，内框宽 3.68 -> tiny 每行最多 13 字）
  rect((0, 0.15), (4.20, 6.25), radius: 0.12, fill: grey.lighten(55%), stroke: 0.8pt + ink)
  content((2.10, 5.95), anchor: "center", small[*本地轻薄客户端主机*])
  content((2.10, 5.58), anchor: "center", tiny[零源码落盘，专注交互渲染])

  unit(draw, (0.26, 3.85), (3.94, 5.25),
    align(center)[*编辑器前端界面*\
      #tiny[毫秒级按键回显与高亮 \ 跨文件跳转与差异视图]],
    new: true)

  unit(draw, (0.26, 2.15), (3.94, 3.55),
    align(center)[*SSH 客户端与私钥*\
      #tiny[`id_ed25519` 私钥签名 \ `config` 别名与跳板]],
    new: false)

  unit(draw, (0.26, 0.45), (3.94, 1.85),
    align(center)[*本地浏览器视图*\
      #tiny[访问本地回环映射端口 \ 查看远端实验仪表盘]],
    bg: okc.lighten(90%), c: okc)

  // 中间：SSH 加密隧道（宽 2.85 -> tiny 每行最多 9 字）
  unit(draw, (4.50, 1.55), (7.35, 4.95),
    align(center)[*SSH 加密隧道*\
      #v(2pt)
      #tiny[非对称密钥挑战认证] \
      #tiny[`JSON-RPC` 消息流] \
      #tiny[`-L` 本地端口转发] \
      #tiny[免暴露远端公网端口]],
    bg: accent.lighten(92%), c: accent, w: 0.9pt)

  line((3.94, 4.45), (4.50, 3.95), stroke: 0.85pt + accent, mark: arrow(accent))
  line((3.94, 2.85), (4.50, 3.15), stroke: 0.85pt + ink, mark: arrow(ink))
  line((4.50, 2.15), (3.94, 1.25), stroke: 0.85pt + okc, mark: arrow(okc))

  // 右侧：远端无头多核与加速卡服务器（宽 6.55，内框宽 6.00 -> tiny 每行最多 21 字）
  rect((7.65, 0.15), (14.20, 6.25), radius: 0.12, fill: white, stroke: 0.85pt + accent)
  content((10.92, 5.95), anchor: "center", small(text(fill: accent)[*远端无图形界面 Linux 计算服务器*]))
  content((10.92, 5.58), anchor: "center", tiny[承载全量代码库、编译工具链与异构加速卡])

  unit(draw, (7.92, 3.65), (10.72, 5.25),
    align(center)[*无头编辑器服务端*\
      #tiny[文件监听与增量同步 \ 插件宿主与调试桥接]],
    new: true)

  unit(draw, (11.08, 3.65), (13.93, 5.25),
    align(center)[*LSP 语言服务器*\
      #tiny[`clangd` / `pyright` \ 语法树全局语义索引 \ 毫秒级符号跳转诊断]],
    new: true, w: 0.9pt)

  line((10.72, 4.45), (11.08, 4.45), stroke: 0.85pt + accent, mark: arrow(accent))
  line((7.35, 3.95), (7.92, 4.45), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (7.92, 2.05), (13.93, 3.25),
    align(center)[*构建工具链、源码树与 `tmux` 终端*\
      #tiny[读取 `compile_commands.json`，执行多核构建与调试]],
    new: false)

  line((12.50, 3.65), (12.50, 3.25), stroke: 0.8pt + ink, mark: arrow(ink))
  line((9.32, 3.65), (9.32, 3.25), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (7.92, 0.45), (13.93, 1.70),
    align(center)[*远端仅绑定本地回环的分析与监控服务*\
      #tiny[仅监听远端 `127.0.0.1`，经加密隧道安全映射回本地]],
    bg: okc.lighten(90%), c: okc)

  line((7.92, 1.10), (7.35, 2.15), stroke: 0.85pt + okc, mark: arrow(okc))
})
