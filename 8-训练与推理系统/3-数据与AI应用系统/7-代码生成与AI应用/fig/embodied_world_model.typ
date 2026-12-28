// 8.3.7 具身智能快慢双系统分层控制与潜空间世界模型反事实想象推演闭环图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 顶左 慢系统 高层语义与任务规划层 (1-5 Hz) (x: 0.0 .. 6.20, y: 4.80 .. 7.80)
  rect((0.0, 4.80), (6.20, 7.80), radius: 0.12, fill: soft, stroke: 0.8pt + accent)
  content((3.10, 7.48), anchor: "center", text(weight: "bold", fill: accent, [慢系统  高层多模态语义规划（1-5 Hz）]))

  unit(draw, (0.22, 5.02), (5.98, 7.12), bg: white, c: accent, [
    #small[*视觉-语言-动作（VLA）基座模型*]\
    #tiny[输入多视角相机视觉流与自然语言指令\ 执行开放世界物体识别与空间关系推理\ 拆解长程阶段子目标位姿与异常重规划]
  ])

  // 顶右 潜空间世界模型反事实推演引擎 (x: 6.75 .. 14.20, y: 4.80 .. 7.80)
  rect((6.75, 4.80), (14.20, 7.80), radius: 0.12, fill: soft, stroke: 0.8pt + purp)
  content((10.47, 7.48), anchor: "center", text(weight: "bold", fill: purp, [潜空间世界模型反事实推演（JEPA / Dreamer 类）]))

  line((6.20, 6.10), (6.75, 6.10), stroke: 0.85pt + purp, mark: arrow(purp))

  unit(draw, (6.97, 6.05), (13.98, 7.12), bg: purp.lighten(93%), c: purp, [
    #small[*紧凑潜状态动力学预测* $z_(t+1) = hat(f)(z_t, a_t)$]\
    #tiny[免除高维像素纹理重构，直接预测物理状态转移与风险 $hat(r)(z_(t+1))$]
  ])

  unit(draw, (6.97, 4.98), (10.35, 5.88), bg: warn.lighten(92%), c: warn, [
    #tiny[*想象轨迹 A（虚拟拦截）*\ 预测第 2 步碰障碍，零损伤剪枝]
  ])
  unit(draw, (10.60, 4.98), (13.98, 5.88), bg: okc.lighten(90%), c: okc, [
    #tiny[*想象轨迹 B（优选下发）*\ 绕障贴近子目标，下发最优首步]
  ])

  // 下左 快系统 机载硬实时运动控制层 (50-500 Hz) (x: 0.0 .. 8.85, y: 1.55 .. 4.25)
  rect((0.0, 1.55), (8.85, 4.25), radius: 0.12, fill: soft, stroke: 0.8pt + amb)
  content((4.42, 3.93), anchor: "center", text(weight: "bold", fill: amb, [快系统  机载边缘硬实时伺服控制回路（50-500 Hz）]))

  // 从慢系统与世界模型下发参考轨迹到快系统
  line((3.10, 4.80), (3.10, 4.25), stroke: 0.85pt + accent, mark: arrow(accent))
  line((12.29, 4.98), (12.29, 4.50), stroke: 0.85pt + okc)
  line((12.29, 4.50), (6.50, 4.50), stroke: 0.85pt + okc)
  line((6.50, 4.50), (6.50, 4.25), stroke: 0.85pt + okc, mark: arrow(okc))

  unit(draw, (0.22, 1.78), (4.35, 3.58), bg: white, c: amb, [
    #small[*扩散策略 / 模型预测控制*]\
    #tiny[部署于 3.6.6 机载低功耗 SoC\ 免除广域网数百毫秒往返抖动\ 生成平滑多模态连续动作块]
  ])

  line((4.35, 2.68), (4.72, 2.68), stroke: 0.85pt + amb, mark: arrow(amb))

  unit(draw, (4.72, 1.78), (8.63, 3.58), bg: amb.lighten(92%), c: amb, [
    #small[*关节力矩伺服与安全包线*]\
    #tiny[`2-20 ms` 融合编码器与 IMU\ 近距突发障碍厘米级盲行制动\ 硬实时守护接触力矩安全上限]
  ])

  // 下右 三维物理世界与机器人本体 (x: 9.40 .. 14.20, y: 1.55 .. 4.25)
  line((8.85, 2.68), (9.40, 2.68), stroke: 0.90pt + okc, mark: arrow(okc))

  unit(draw, (9.40, 1.55), (14.20, 4.25), bg: okc.lighten(92%), c: okc, [
    #small[*三维物理环境与机器人本体*]\
    #tiny[机械臂与移动底盘执行器施力\ 改变真实物理环境状态 $s_(t+1)$\ 相机、六维力与本体编码器\ 分频闭环回传快慢双系统]
  ])

  // 物理环境高频本体反馈回快系统
  line((11.80, 1.55), (11.80, 1.25), stroke: 0.80pt + ink)
  line((11.80, 1.25), (6.67, 1.25), stroke: 0.80pt + ink)
  line((6.67, 1.25), (6.67, 1.55), stroke: 0.80pt + ink, mark: arrow(ink))

  // 底部 物理交互数据来源与 Sim-to-Real 底座 (x: 0.0 .. 14.20, y: 0.0 .. 0.98)
  unit(draw, (0.0, 0.0), (14.20, 0.98), bg: grey, c: ink, [
    #tiny[*具身训练数据底座*   整合人类遥操作高精示教、跨机器人本体共享数据集、物理仿真器大规模并行域随机化（Sim-to-Real 虚实迁移）与世界模型合成交互轨迹]
  ])
})
