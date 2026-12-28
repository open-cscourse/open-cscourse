// 四类端侧参数更新范式的前向激活缓存开销与反向梯度流对比。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 1. 全量微调
  rect((0.15, 0.15), (3.35, 5.55), radius: 0.12, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(35%))
  content((1.75, 5.22), small[*全量参数微调*])
  unit(draw, (0.35, 4.15), (3.15, 4.78), tiny[层 1 调 $W_1, b_1$ 存 $x_1$], bg: warn.lighten(88%), c: warn)
  unit(draw, (0.35, 3.32), (3.15, 3.95), tiny[层 2 调 $W_2, b_2$ 存 $x_2$], bg: warn.lighten(88%), c: warn)
  unit(draw, (0.35, 2.49), (3.15, 3.12), tiny[层 3 调 $W_3, b_3$ 存 $x_3$], bg: warn.lighten(88%), c: warn)
  unit(draw, (0.35, 1.66), (3.15, 2.29), tiny[分类头调 $W_4$ 存 $x_4$], bg: warn.lighten(88%), c: warn)
  unit(draw, (0.31, 0.30), (3.19, 1.44),
    tiny[须保留全网中间激活 \ 内存较推理暴涨数倍 \ 严重超出百 KB 硬墙],
    bg: white, c: warn)

  // 2. 仅微调分类头
  rect((3.65, 0.15), (6.85, 5.55), radius: 0.12, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(35%))
  content((5.25, 5.22), small[*仅微调末端分类头*])
  unit(draw, (3.85, 4.15), (6.65, 4.78), tiny[层 1 冻结（免反传）], bg: grey, c: ink.lighten(40%))
  unit(draw, (3.85, 3.32), (6.65, 3.95), tiny[层 2 冻结（免反传）], bg: grey, c: ink.lighten(40%))
  unit(draw, (3.85, 2.49), (6.65, 3.12), tiny[层 3 冻结（免反传）], bg: grey, c: ink.lighten(40%))
  unit(draw, (3.85, 1.66), (6.65, 2.29), tiny[分类头调 $W_4$ 存 $x_4$], new: true)
  unit(draw, (3.81, 0.30), (6.69, 1.44),
    tiny[仅存末端池化特征 \ 额外内存开销极小 \ 骨干表征失配精度低],
    bg: white, c: ink.lighten(20%))

  // 3. 仅微调偏置项 BitFit
  rect((7.15, 0.15), (10.35, 5.55), radius: 0.12, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(35%))
  content((8.75, 5.22), small[*仅微调全网偏置项*])
  unit(draw, (7.35, 4.15), (10.15, 4.78), tiny[层 1 调 $b_1$ 存门控掩码], bg: warm.lighten(88%), c: warm)
  unit(draw, (7.35, 3.32), (10.15, 3.95), tiny[层 2 调 $b_2$ 存门控掩码], bg: warm.lighten(88%), c: warm)
  unit(draw, (7.35, 2.49), (10.15, 3.12), tiny[层 3 调 $b_3$ 存门控掩码], bg: warm.lighten(88%), c: warm)
  unit(draw, (7.35, 1.66), (10.15, 2.29), tiny[分类头调 $W_4, b_4$ 存 $x_4$], bg: warm.lighten(88%), c: warm)
  unit(draw, (7.31, 0.30), (10.19, 1.44),
    tiny[免存卷积输入张量 \ 深层反传仍留激活态 \ 一维平移适配力不足],
    bg: white, c: warm)

  // 4. 稀疏层与稀疏通道更新 MCUNetV3
  rect((10.65, 0.15), (13.85, 5.55), radius: 0.12, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(35%))
  content((12.25, 5.22), small[*稀疏层与稀疏通道*])
  unit(draw, (10.85, 4.15), (13.65, 4.78), tiny[层 1 截断（零缓存）], bg: grey, c: ink.lighten(40%))
  unit(draw, (10.85, 3.32), (13.65, 3.95), tiny[层 2 仅更新偏置 $b_2$], new: true)
  unit(draw, (10.85, 2.49), (13.65, 3.12), tiny[层 3 切片存 $x_(3,S)$], bg: okcol.lighten(86%), c: okcol)
  unit(draw, (10.85, 1.66), (13.65, 2.29), tiny[分类头调 $W_4, b_4$ 存 $x_4$], new: true)
  unit(draw, (10.81, 0.30), (13.69, 1.44),
    tiny[浅层截断省高维掩码 \ 高收益层切片存 $x_S$ \ 256 KB 内追平全微调],
    bg: okcol.lighten(92%), c: okcol)
})
