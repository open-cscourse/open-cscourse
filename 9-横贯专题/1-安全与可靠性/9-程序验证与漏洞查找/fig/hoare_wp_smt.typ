// 9.1.9 霍尔逻辑最弱前置条件、循环不变式与 SMT 求解闭环图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.05

  // 顶部标题横幅
  unit(draw, (0, 5.62), (W, 6.32),
    align(center)[*演绎验证闭环（从霍尔三元组 $\{P\} space C space \{Q\}$ 经最弱前置条件推演至 SMT 位向量裁决）*],
    bg: grey, c: ink, w: 0.8pt)

  // 左列 规约、程序与循环归纳
  unit(draw, (0, 3.58), (4.10, 5.34),
    align(center)[*1. 源码与霍尔规约*\
      #v(2pt)
      #tiny[前置条件 $P$（输入合法域）\ 程序语句 $C$（分支与循环）\ 后置条件 $Q$（越界与功能断言）]],
    new: true, w: 0.85pt)

  line((2.05, 3.58), (2.05, 3.08), stroke: 0.85pt + accent, mark: arrow(accent))
  content((2.18, 3.33), anchor: "west", tiny[归纳消解无界循环])

  unit(draw, (0, 1.05), (4.10, 3.04),
    align(center)[*2. 循环不变式 $I$ 与秩函数 $V$*\
      #v(2pt)
      #tiny[初态成立 $P => I$ \ 单步保持 $\{I and B\} space S space \{I\}$ \ 退出蕴含 $(I and not B) => Q$ \ 单调递减 $V >= 0$ 保证终止]],
    bg: accent.lighten(93%), c: accent, w: 0.85pt)

  // 中列 WP 反向推演与取反 SMT 求解
  line((4.10, 4.46), (4.62, 4.46), stroke: 0.85pt + ink, mark: arrow(ink))
  line((4.10, 2.05), (4.62, 2.05), stroke: 0.85pt + ink, mark: arrow(ink))

  unit(draw, (4.65, 3.58), (8.70, 5.34),
    align(center)[*3. 最弱前置条件推演*\
      #v(2pt)
      #tiny[自后向前按赋值替换 $"wp"(x:=E, Q)$ \ 将控制流归约为纯数学命题 \ 生成有限条验证条件 $"VC"_1 dots "VC"_k$]],
    new: false, w: 0.85pt)

  line((6.675, 3.58), (6.675, 3.08), stroke: 0.85pt + ink, mark: arrow(ink))
  content((6.80, 3.33), anchor: "west", tiny[命题取反 $not "VC"_i$])

  unit(draw, (4.65, 1.05), (8.70, 3.04),
    align(center)[*4. SMT 求解器（如 Z3）*\
      #v(2pt)
      #tiny[CDCL 布尔冲突子句学习引擎 \ 耦合定长位向量（模 $2^w$ 回绕）\ 数组读写与线性整数算术理论 \ 搜索使 $not "VC"_i$ 成立的赋值]],
    bg: gold.lighten(91%), c: gold, w: 0.9pt)

  // 右列 UNSAT 与 SAT 两条分支结果（留出 1.12 cm 洁净通道标注判定结果）
  line((8.70, 2.42), (9.22, 2.42), (9.22, 4.46), (9.80, 4.46), stroke: 0.9pt + ok, mark: arrow(ok))
  content((9.26, 3.72), anchor: "center", align(center, tiny(text(fill: ok)[*UNSAT*])))

  unit(draw, (9.84, 3.26), (W, 5.34),
    align(center)[#text(fill: ok)[*不可满足（定理得证）*]\
      #v(1pt)
      #tiny[$not "VC"$ 无解等价于 $"VC"$ 恒真 \ 覆盖全状态空间（如 $2^(64)$ 输入）\ 安全中点 `low+((high-low)>>1)` \ 根除无符号相加回绕溢出隐患]],
    bg: ok.lighten(91%), c: ok, w: 0.9pt)

  line((8.70, 1.72), (9.80, 1.72), stroke: 0.9pt + warn, mark: arrow(warn))
  content((9.25, 2.00), anchor: "center", tiny(text(fill: warn)[*SAT*]))

  unit(draw, (9.84, 1.05), (W, 3.04),
    align(center)[#text(fill: warn)[*可满足（吐出具体反例）*]\
      #v(2pt)
      #tiny[给出违背规约的精确变量赋值 \ 8 位中点 `((low+high)&0xFF)>>1` \ 求出 `low=1, high=255` \ 相加回绕得 `mid=0 < low`]],
    bg: warn.lighten(91%), c: warn, w: 0.9pt)

  // 底部反例反馈回路
  line((11.94, 1.05), (11.94, 0.36), (2.05, 0.36), (2.05, 1.01),
    stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"), mark: arrow(warn))
  content((6.98, 0.60), anchor: "center",
    tiny(text(fill: warn)[反例驱动修复源码算术缺陷，或精化过弱的循环不变式 $I$ 后重新验证]))
})
