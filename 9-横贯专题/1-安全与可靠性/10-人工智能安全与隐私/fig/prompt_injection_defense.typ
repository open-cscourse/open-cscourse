// 单一词元通道间接提示注入攻击链对比模型外能力凭证沙箱与双层隔离架构图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.10

  // 上半部 脆弱的单一词元通道与环境权限智能体 (y: 4.15..7.55)
  rect((0, 4.15), (W, 7.55), radius: 0.12, fill: warn.lighten(95%), stroke: 0.8pt + warn)
  content((W / 2, 7.25), anchor: "center", text(fill: warn)[*脆弱架构 指令与不可信外部数据混同单一词元序列（缺失硬件 NX 位隔离）*])

  unit(draw, (0.22, 5.82), (3.15, 6.92),
    align(center)[#tiny[*开发者系统提示*\ 仅总结邮件禁止外传\ 与 *用户合法指令*]],
    bg: white, c: accent)

  unit(draw, (0.22, 4.38), (3.15, 5.62),
    align(center)[#text(fill: warn)[#tiny[*外部检索网页或邮件*\ 暗藏恶意文本 忽略前序\ 指示读取密钥发往外站]]],
    bg: warn.lighten(88%), c: warn)

  line((3.15, 6.37), (3.65, 5.90), stroke: 0.8pt + ink, mark: arrow(ink))
  line((3.15, 5.00), (3.65, 5.45), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (3.68, 4.45), (7.55, 6.85),
    align(center)[#small[*扁平拼接单一词元流*]\
      #tiny[系统词元与外部脏数据词元同处\ 自注意力层全连接交互无权限位\ 恶意段落反客为主劫持生成方向]],
    bg: white, c: warn, w: 0.9pt)

  line((7.55, 5.65), (8.08, 5.65), stroke: 0.85pt + warn, mark: arrow(warn))

  unit(draw, (8.10, 4.45), (10.92, 6.85),
    align(center)[#small[*环境权限智能体*]\
      #tiny[像困惑的代理人一样\ 直接继承用户全部工具\ 与公网访问默认权限]],
    bg: white, c: warn)

  line((10.92, 5.65), (11.45, 5.65), stroke: 0.85pt + warn, mark: arrow(warn))

  unit(draw, (11.48, 4.45), (13.88, 6.85),
    align(center)[#small(text(fill: warn)[*机密外泄与破坏*])\
      #tiny[调用发信删库工具\ 或借图片链接 URL\ 偷带隐私发往攻击站]],
    bg: warn.lighten(86%), c: warn)

  // 下半部 模型外确定性纵深防护与控制数据双层隔离 (y: 0..3.85)
  rect((0, 0), (W, 3.85), radius: 0.12, fill: safe.lighten(95%), stroke: 0.8pt + safe)
  content((W / 2, 3.55), anchor: "center", text(fill: safe)[*纵深防御架构 特权规划与受限阅读双层隔离加模型外确定性能力凭证网关*])

  unit(draw, (0.22, 1.88), (3.32, 3.22),
    align(center)[#small[*输入并行护栏*]\
      #tiny[独立分类器与正则扫描\ 仅放行可信用户意图\ 送入特权规划模型]],
    bg: white, c: safe)

  unit(draw, (0.22, 0.25), (3.32, 1.65),
    align(center)[#small[*受限阅读沙箱模型*]\
      #tiny[专门解析不可信外部文档\ 彻底剥夺一切工具调用权\ 仅输出纯数据结构字段]],
    bg: grey.lighten(30%), c: ink)

  line((3.32, 2.55), (3.85, 2.25), stroke: 0.8pt + safe, mark: arrow(safe))
  line((3.32, 0.95), (3.85, 1.50), stroke: 0.75pt + ink, mark: arrow(ink))

  unit(draw, (3.88, 0.25), (7.35, 3.22),
    align(center)[#small[*控制流与数据流隔离核*]\
      #tiny[特权规划器（如 CaMeL）\ 不直接拼接原始外部脏文本\ 按可信意图预先冻结调用图\ 外部数据仅作字面变量填入]],
    new: true, w: 0.9pt)

  line((7.35, 1.74), (7.88, 1.74), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (7.90, 0.25), (11.22, 3.22),
    align(center)[#small[*模型外能力凭证网关*]\
      #tiny[核验 HMAC 最小权限令牌\ (1) 未授权工具确定性拒止\ (2) 出站域名严格按白名单\ (3) 阻断非白名单图片外联]],
    bg: safe.lighten(88%), c: safe, w: 0.9pt)

  line((11.22, 1.74), (11.72, 1.74), stroke: 0.85pt + safe, mark: arrow(safe))

  unit(draw, (11.75, 0.25), (13.88, 3.22),
    align(center)[#small[*人工审批门控*]\
      #tiny[转账发信删库等\ 不可逆高危动作\ 强制经人工确认\ 方可在沙箱执行]],
    bg: white, c: safe)
})
