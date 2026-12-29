// 1.2.2 语言服务器协议解耦前端编辑器与远端编译索引架构
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.2), (5.2, 5.8), radius: 0.14, fill: grey, stroke: 0.8pt + ink)
  content((2.6, 5.38), anchor: "center", small[*本地轻量编辑器前端*])

  unit(draw, (0.3, 3.1), (4.9, 4.8),
    align(center)[*跨编辑器统一界面*\
      #tiny[VS Code / Zed / Neovim] \
      #tiny[本地原生帧率按键回显]],
    new: true)

  unit(draw, (0.3, 0.6), (4.9, 2.3),
    align(center)[*无状态零源码落盘*\
      #tiny[仅缓存当前可视窗口文本] \
      #tiny[渲染补全弹窗与诊断标记]],
    new: false)

  unit(draw, (6.0, 1.4), (10.6, 4.6),
    align(center)[*LSP 标准协议通道*\
      #v(3pt)
      #tiny[SSH 隧道承载 JSON-RPC] \
      #tiny[解耦渲染与语义分析] \
      #tiny[适配由 $M times N$ 降为 $M + N$]],
    bg: accent.lighten(91%), c: accent, w: 0.9pt)

  rect((11.4, 0.2), (17.6, 5.8), radius: 0.14, fill: white, stroke: 0.85pt + accent)
  content((14.5, 5.38), anchor: "center", small(text(fill: accent)[*远端语义索引与源码区*]))

  unit(draw, (11.7, 3.1), (17.3, 4.8),
    align(center)[*后端专业语言服务器*\
      #tiny[`clangd` / `pyright` 独立进程] \
      #tiny[构建全局抽象语法树索引]],
    new: true, w: 0.9pt)

  unit(draw, (11.7, 0.6), (17.3, 2.3),
    align(center)[*远端源码树与构建配置*\
      #tiny[读取 `compile_commands.json`] \
      #tiny[毫秒级响应跨目录跳转]],
    bg: okc.lighten(90%), c: okc)

  line((4.9, 3.8), (6.0, 3.4), stroke: 0.85pt + accent, mark: arrow(accent))
  line((10.6, 3.4), (11.7, 3.8), stroke: 0.85pt + accent, mark: arrow(accent))
  line((11.7, 3.2), (10.6, 2.6), stroke: 0.85pt + okc, mark: arrow(okc))
  line((6.0, 2.6), (4.9, 1.8), stroke: 0.85pt + okc, mark: arrow(okc))
  line((14.5, 2.3), (14.5, 3.1), stroke: 0.8pt + ink, mark: arrow(ink))
})
