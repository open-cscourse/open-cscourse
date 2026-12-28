// 3.6.1 驱动强度（X1/X2/X4）权衡与多阈值电压（HVT/SVT/LVT）关键路径选型图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏 [0, 6.85] 驱动强度分档与扇出转换时间权衡
  rect((0, 0), (6.85, 6.20), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.42, 5.90), anchor: "center", [*驱动强度分档（`X1 / X2 / X4`）的双向权衡*])

  // X1 vs X4 并联晶体管沟道指示意
  unit(draw, (0.30, 4.44), (2.22, 5.52),
    tiny[*`BUF_X1`*\ 单指沟道 $1 W$\ $R_"drv"$ 大、$C_"in"$ 小], bg: white, c: ink)
  unit(draw, (2.40, 4.44), (4.40, 5.52),
    tiny[*`BUF_X2`*\ 双指并联 $2 W$\ 面积与 $C_"in" times 2$], bg: accent.lighten(92%), c: accent)
  unit(draw, (4.58, 4.44), (6.55, 5.52),
    tiny[*`BUF_X4`*\ 四指并联 $4 W$\ $R_"drv" / 4$、$C_"in" times 4$], bg: okcol.lighten(90%), c: okcol)

  // 重负载 24 fF 两级链路对比
  unit(draw, (0.30, 2.34), (6.55, 4.18),
    align(center)[*重扇出（`24 fF`）接次级 `X1`（`8 fF`）实测*\
      #v(2pt)
      #tiny[首级选 `X1` 延迟 `40.9 ps`，输出缓至 `53.9 ps`\
      拖累次级至 `29.4 ps`，两级总延迟 *`70.3 ps`*\
      首级换 `X4` 收陡至 `19.9 ps`，总延迟 *`41.2 ps`*]],
    bg: white, c: accent)

  unit(draw, (0.30, 0.24), (6.55, 2.08),
    align(center)[*高驱动档位代价与锥形缓冲准则*\
      #v(2pt)
      #tiny[档位翻倍令本级输入栅电容 $C_"in"$ 同步翻倍\
      反过来加重前级驱动单元的输出负载电容\
      工程遵循逻辑努力按 `3` 至 `4` 倍逐级放大]],
    bg: warn.lighten(93%), c: warn)

  // 右栏 [7.22, 14.15] 多阈值电压 HVT / SVT / LVT 零面积扰动替换
  rect((7.22, 0), (14.15, 6.20), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.68, 5.90), anchor: "center", [*同外框多阈值（`HVT / SVT / LVT`）路径替换*])

  // 三档阈值柱状特征卡
  unit(draw, (7.48, 4.20), (9.48, 5.52),
    tiny[*高阈值 `HVT`*\ 延迟 *`1.00x`*\ 漏电 *`1.0x`*\ 非关键路径主力],
    bg: okcol.lighten(90%), c: okcol)
  unit(draw, (9.68, 4.20), (11.68, 5.52),
    tiny[*标准阈值 `SVT`*\ 延迟 *`0.82x`*\ 漏电 *`5.5x`*\ 中等裕量路径],
    bg: accent.lighten(90%), c: accent)
  unit(draw, (11.88, 4.20), (13.88, 5.52),
    tiny[*低阈值 `LVT`*\ 延迟 *`0.66x`*\ 漏电 *`28.0x`*\ 点缀负裕量级],
    bg: warn.lighten(90%), c: warn)

  // 6 级组合路径原位替换示意
  content((10.68, 3.84), anchor: "center",
    tiny[*`6` 级路径（约束 `515 ps`）同外框原位替换（免重布线）*])

  let stages = (
    ([`G1`\ `LVT`], warn),
    ([`G2`\ `LVT`], warn),
    ([`G3`\ `SVT`], accent),
    ([`G4`\ `HVT`], okcol),
    ([`G5`\ `HVT`], okcol),
    ([`G6`\ `HVT`], okcol),
  )
  for k in range(6) {
    let sx = 7.50 + k * 1.08
    let (lbl, col) = stages.at(k)
    unit(draw, (sx, 2.66), (sx + 0.90, 3.52), tiny[*#lbl*], bg: col.lighten(88%), c: col)
    if k < 5 {
      line((sx + 0.90, 3.09), (sx + 1.08, 3.09), stroke: 0.7pt + ink, mark: arrow(ink))
    }
  }

  // 三种方案对比底卡
  unit(draw, (7.48, 0.24), (13.88, 2.38),
    align(center)[*三种阈值分配的时序与静态漏电核算*\
      #v(2pt)
      #tiny[全 `HVT` 延迟 `640.0 ps`（违例），漏电 `17.0 uW`\
      全 `LVT` 延迟 `422.4 ps`（达标），漏电 `476.0 uW`\
      *混合选型* `487.8 ps` 达标，漏电 `107.0 uW`（*省 `77.5%`*）]],
    bg: white, c: ink)
})
