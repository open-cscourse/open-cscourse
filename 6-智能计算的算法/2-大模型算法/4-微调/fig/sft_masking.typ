// 6.2.4 多轮对话与工具调用 ChatML 词元流及响应掩码损失屏蔽机制示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.16

  // 上半部对比基座续写与指令监督微调
  unit(draw, (0, 4.92), (6.88, 6.32),
    align(center)[*预训练基座分布（纯文档续写）*\
      #v(2pt)
      #tiny[输入“1. 将苹果译为英文”后，基座按网页题库分布\ 高概率续写“2. 将香蕉译为英文”，缺乏对话响应意识]],
    bg: grey, c: ink, w: 0.8pt)

  unit(draw, (7.28, 4.92), (W, 6.32),
    align(center)[*指令监督微调分布（角色隔离与响应）*\
      #v(2pt)
      #tiny[以特殊词元标定角色边界，令模型识别用户意图\ 并在助手区段输出“Apple”及结束符 `<|im_end|>`]],
    new: true, w: 0.85pt)

  line((6.92, 5.62), (7.24, 5.62), stroke: 0.9pt + accent, mark: arrow(accent))

  // 下半部多轮与工具调用序列响应掩码展开
  content((W / 2, 4.50), anchor: "center",
    small[*多轮对话与工具调用序列的前向因果可见性及反向损失掩码（`ignore_index = -100`）*])

  // 五个连续词元区段，总宽 14.16 cm，每段约 2.75 cm，单行控制在 10 个汉字或 18 个等宽字符以内
  let segs = (
    (0.00, 2.66, [系统提示段], [`<|im_start|>` `system` \ 角色与工具规范 \ `<|im_end|>`], false, [全部置 `-100` \ 梯度严格为 0]),
    (2.78, 5.44, [用户提问段], [`<|im_start|>` `user` \ 查北京今日气温 \ `<|im_end|>`], false, [全部置 `-100` \ 梯度严格为 0]),
    (5.56, 8.42, [助手调用工具段], [`<|im_start|>` 助手头 \ `<tool_call>` 参数 \ `</tool_call>` 结束符], true, [角色头置 `-100` \ 调用与结束符计损]),
    (8.54, 11.30, [外部工具返回段], [`<|im_start|>` `user` \ `<tool_response>` \ 22℃ 与结束符], false, [全部置 `-100` \ 不背诵外部返回值]),
    (11.42, 14.16, [助手最终答复段], [`<|im_start|>` 助手头 \ 今日气温为 22℃ \ `<|im_end|>`], true, [角色头置 `-100` \ 答复与结束符计损]),
  )

  for (x0, x1, title, tok_txt, is_loss, lbl_txt) in segs {
    let xm = (x0 + x1) / 2
    content((xm, 4.06), anchor: "center", tiny(if is_loss { text(fill: accent)[*#title*] } else { [*#title*] }))
    unit(draw, (x0, 2.52), (x1, 3.84),
      tiny(tok_txt),
      bg: if is_loss { accent.lighten(88%) } else { grey },
      c: if is_loss { accent } else { ink.lighten(25%) },
      w: if is_loss { 0.9pt } else { 0.75pt })

    line((xm, 2.52), (xm, 2.04),
      stroke: 0.8pt + (if is_loss { accent } else { ink.lighten(35%) }),
      mark: arrow(if is_loss { accent } else { ink.lighten(35%) }))

    unit(draw, (x0, 1.02), (x1, 2.02),
      tiny(if is_loss { text(fill: accent)[*#lbl_txt*] } else { text(fill: ink.lighten(15%))[#lbl_txt] }),
      bg: if is_loss { ok_c.lighten(90%) } else { white },
      c: if is_loss { ok_c } else { ink.lighten(35%) },
      w: 0.8pt)
  }

  // 底部前向因果注意力横跨全序列示意带（拆为两行，绝不超宽）
  unit(draw, (0, 0.04), (W, 0.84),
    tiny[*前向传播因果自注意力覆盖完整序列*，使助手位置通过键值缓存读取前序系统规范、用户问题与工具返回结果\
      *反向传播仅在有效助手词元上归一化求交叉熵梯度*，被屏蔽区段的目标标签统一设为 `-100`],
    bg: white, c: accent, w: 0.8pt)
})
