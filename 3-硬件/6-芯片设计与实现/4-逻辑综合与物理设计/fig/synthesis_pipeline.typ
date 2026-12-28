// 3.6.4 可综合 RTL 子集边界、三大输入契约与逻辑综合三阶段流水线。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏 [0, 6.85] 可综合子集边界与综合三大输入契约
  rect((0, 0), (6.85, 6.30), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.42, 6.00), anchor: "center", [*可综合 RTL 子集与三大输入契约*])

  unit(draw, (0.28, 4.30), (3.28, 5.64),
    align(center)[#tiny(text(fill: warn)[*不可综合仿真语法*])\
      #v(2pt)
      #tiny[`#5` 延时无对应硬件\
      `initial` 块不可落地\
      动态循环与文件读写]],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (3.55, 4.30), (6.58, 5.64),
    align(center)[#tiny(text(fill: okcol)[*可综合硬件子集*])\
      #v(2pt)
      #tiny[边沿触发 `always_ff`\
      完备分支 `always_comb`\
      定界循环做空间展开]],
    bg: okcol.lighten(91%), c: okcol)

  content((3.42, 3.92), anchor: "center", tiny[*逻辑综合器协同读取的三类输入契约*])

  unit(draw, (0.28, 2.52), (2.22, 3.66),
    tiny[*可综合 RTL*\ 寄存器与组合\ 布尔传输规约], bg: white, c: accent)
  unit(draw, (2.40, 2.52), (4.44, 3.66),
    tiny[*SDC 约束*\ 时钟与端口延时\ 伪路径多周期], bg: accent.lighten(91%), c: accent)
  unit(draw, (4.62, 2.52), (6.58, 3.66),
    tiny[*Liberty `.lib`*\ 单元面积功耗\ NLDM 时序表], bg: okcol.lighten(91%), c: okcol)

  line((1.25, 2.52), (1.25, 2.08), (3.42, 2.08), (3.42, 1.82), stroke: 0.75pt + accent, mark: arrow(accent))
  line((3.42, 2.52), (3.42, 1.82), stroke: 0.75pt + accent, mark: arrow(accent))
  line((5.60, 2.52), (5.60, 2.08), (3.42, 2.08), stroke: 0.75pt + okcol)

  unit(draw, (0.28, 0.24), (6.58, 1.80),
    align(center)[*SDC 时序例外对综合搜索空间的裁剪*\
      #v(2pt)
      #tiny[`set_false_path` 豁免异步与静态配置路径\
      `set_multicycle_path` 放宽多拍慢运算约束\
      避免在非单拍路径上盲目堆砌高驱动大单元]],
    bg: white, c: ink)

  // 右栏 [7.22, 14.15] 逻辑综合三阶段变换流水线
  rect((7.22, 0), (14.15, 6.30), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.68, 6.00), anchor: "center", [*逻辑综合三阶段变换流水线*])

  unit(draw, (7.48, 4.38), (13.88, 5.64),
    align(center)[*1. 翻译与精细化（Translation）*\
      #v(2pt)
      #tiny[解析参数化模块与定界循环，推断选择器与触发器\
      生成与代工厂无关的通用布尔网表（`GTECH`）]],
    bg: white, c: accent)

  line((10.68, 4.38), (10.68, 4.02), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (7.48, 2.38), (13.88, 4.00),
    align(center)[*2. 工艺无关逻辑优化（Optimization）*\
      #v(2pt)
      #tiny[在与非图（`AIG`）上执行常数传播与死代码消除\
      经布尔多级化简与公共子表达式提取合并算子\
      如 `(a&b)|(a&c)` 提取公因式化为 `a&(b|c)`]],
    bg: accent.lighten(92%), c: accent)

  line((10.68, 2.38), (10.68, 2.02), stroke: 0.85pt + okcol, mark: arrow(okcol))

  unit(draw, (7.48, 0.24), (13.88, 2.00),
    align(center)[*3. 工艺映射（Technology Mapping）*\
      #v(2pt)
      #tiny[用动态规划树覆盖将 `AIG` 匹配至 `.lib` 单元\
      调用复合门（`AOI21`、`NAND2`）与合适驱动档位\
      输出满足转换时间约束的门级网表与 PPA 报告]],
    bg: okcol.lighten(91%), c: okcol)
})
