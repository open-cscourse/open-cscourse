#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (1.1, 5.05), (6.9, 6.85),
    small[客户端会话令牌\
      `write_vv = [1, 0]`\
      `read_vv  = [1, 0]`],
    bg: accent.lighten(92%), c: accent)

  line((2.7, 5.0), (1.9, 3.95), stroke: 0.9pt + ok, mark: arrow(ok))
  line((5.3, 5.0), (6.1, 3.95), stroke: 0.9pt + bad, mark: arrow(bad))

  card(draw, (0.2, 1.95), (3.8, 3.9),
    small[R1 `[1, 0]`\
      1. 写入新值\
      更新令牌],
    bg: ok.lighten(91%), c: ok)

  card(draw, (4.3, 1.95), (7.9, 3.9),
    small[R2 `[0, 0]`\
      2. 进度滞后\
      拦截旧读],
    bg: bad.lighten(92%), c: bad)

  card(draw, (0.2, 0.35), (7.9, 1.45),
    small[3. R1 异步追平 R2 至 `[1, 0]` 后放行],
    bg: soft, c: ink)

  card(draw, (8.5, 3.85), (12.75, 6.85),
    small[读己之所写\
      追平 `write_vv`\
      自身提交写入\
      后续读必可见],
    bg: accent.lighten(92%), c: accent)

  card(draw, (13.1, 3.85), (17.35, 6.85),
    small[单调读保证\
      追平 `read_vv`\
      读到较新版后\
      绝不退回旧版],
    bg: accent.lighten(92%), c: accent)

  card(draw, (8.5, 0.35), (12.75, 3.35),
    small[单调写保证\
      写前追平 `write_vv`\
      同会话多次写\
      各副本严格同序],
    bg: ok.lighten(91%), c: ok)

  card(draw, (13.1, 0.35), (17.35, 3.35),
    small[写后读跟随\
      写前追平 `read_vv`\
      读后再发新写\
      必排所读版后],
    bg: ok.lighten(91%), c: ok)
})
