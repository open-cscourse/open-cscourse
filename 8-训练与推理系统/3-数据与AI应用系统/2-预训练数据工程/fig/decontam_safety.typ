// 8.3.2 基准评测集去污染双层防线与隐私安全过滤架构
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 上半部 基准评测集去污染双层防线 (y: 3.75 .. 7.55)
  rect((0.0, 3.75), (14.2, 7.55), radius: 0.12, fill: soft, stroke: 0.8pt + purp)
  content((7.10, 7.18), anchor: "center", text(weight: "bold", fill: purp, [基准评测集去污染双层防线（守卫 8.3.4 出口评测尺子免于失真）]))

  unit(draw, (0.22, 5.42), (3.40, 6.75), bg: warn.lighten(92%), c: warn, [
    #small[*8.3.4 评测基准题库*]\
    #tiny[`MMLU / GSM8K / HumanEval`\ 公开题干、答案与测试集]
  ])
  unit(draw, (0.22, 3.95), (3.40, 5.18), bg: white, c: accent, [
    #small[*待检预训练语料流*]\
    #tiny[技术博客、刷题帖与代码库]
  ])

  line((3.40, 6.08), (3.85, 6.08), stroke: 0.8pt + warn, mark: arrow(warn))
  line((3.40, 4.56), (3.85, 5.15), stroke: 0.8pt + accent, mark: arrow(accent))

  // 第一道防线 高阶 n-gram 碰撞
  unit(draw, (3.85, 3.95), (7.32, 6.75), bg: white, c: purp, [
    #small[*第一层 高阶 $n$-gram 碰撞*]\
    #tiny[归一化大小写与标点建立题库\ `13-gram` 词串内存哈希索引\ 命中任意评测片段即判为污染\ 拦截网页转载原题与代码题解]
  ])

  line((7.32, 5.35), (7.75, 5.35), stroke: 0.8pt + purp, mark: arrow(purp))

  // 第二道防线 语义嵌入近邻去污染
  unit(draw, (7.75, 3.95), (11.22, 6.75), bg: white, c: purp, [
    #small[*第二层 语义嵌入近邻核验*]\
    #tiny[依托 8.3.1 向量 `ANN` 检索题库\ 高余弦相似度候选送交叉复核\ 捕获英文原题翻译为中文之后\ 逃逸字面匹配的跨语种改写题]
  ])

  line((11.22, 5.35), (11.60, 5.35), stroke: 0.8pt + okc, mark: arrow(okc))

  unit(draw, (11.60, 3.95), (13.98, 6.75), bg: okc.lighten(90%), c: okc, [
    #small[*去污染干净语料*]\
    #tiny[剔除污染篇目或挖除\ 前后缓冲窗口片段\ 确保下游分数真实\ 反映泛化推理水平]
  ])

  // 下半部 个人身份信息 PII 脱敏与有害内容安全过滤 (y: 0.0 .. 3.45)
  rect((0.0, 0.0), (14.2, 3.45), radius: 0.12, fill: soft, stroke: 0.8pt + amb)
  content((7.10, 3.08), anchor: "center", text(weight: "bold", fill: amb, [个人身份信息（PII）细粒度占位脱敏与有害恶意内容安全拦截]))

  // 左半 个人身份信息脱敏
  unit(draw, (0.22, 0.22), (6.95, 2.70), bg: white, c: amb, [
    #small[*PII 隐私凭证检测与占位符替换（衔接 9.1.10 隐私合规）*]\
    #tiny[有限自动机正则匹配电子邮箱、电话号码、身份证号与 `IPv4` 地址\ 结合高信息熵与前缀特征扫描云私钥及访问令牌（`sk-...`、`AKIA...`）\ 用 `<EMAIL>`、`<PHONE>`、`<SECRET_KEY>` 原地替换而保留技术代码上下文]
  ])

  line((6.95, 1.46), (7.35, 1.46), stroke: 0.8pt + amb, mark: arrow(amb))

  // 右半 有害与恶意内容过滤
  unit(draw, (7.35, 0.22), (13.98, 2.70), bg: amb.lighten(92%), c: amb, [
    #small[*有害内容与高危安全威胁分级过滤*]\
    #tiny[权威黑名单与感知哈希严格清零违法侵害材料与极端暴恐文本\ 轻量文本分类器识别恶意软件攻击载荷、钓鱼模板与仇恨煽动页面\ 区分安全防御学术论文与真实攻击指令，避免一刀切削弱安全辨识力]
  ])
})
