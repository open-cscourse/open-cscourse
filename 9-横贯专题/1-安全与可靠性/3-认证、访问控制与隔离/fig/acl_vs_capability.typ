// 9.1.3 Lampson 访问控制矩阵对偶拆分、ACL 困惑的代理人漏洞与 Capability 显式凭证免疫图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽 13.96 cm

  // 顶部：Lampson 访问控制矩阵与行列对偶拆分
  unit(draw, (0, 4.90), (13.96, 6.28),
    align(center)[*Lampson 访问控制矩阵（行对应主体 Subject，列对应客体 Object，单元格记录权限集）*\
      #tiny[按列切分附着于资源侧构成访问控制列表 ACL（易集中审计与撤权，依赖进程环境权限）\
        按行切分持有于主体侧构成能力凭证 Capability（客体引用与权限绑定，显式持证调用）]],
    new: true, w: 0.85pt)

  // 左栏：ACL 环境权限与困惑的代理人漏洞（x = 0..6.70）
  rect((0, 0.08), (6.70, 4.60), radius: 0.12, fill: warn.lighten(96%), stroke: 0.9pt + warn)
  content((3.35, 4.30), anchor: "center", text(fill: warn)[*按列存储 ACL 与“困惑的代理人”攻击*])

  unit(draw, (0.20, 2.86), (2.28, 3.96),
    align(center)[#small[*低权限用户*]\ #tiny[`mallory`\ 无计费写权限]],
    bg: white, c: ink)

  unit(draw, (4.30, 2.86), (6.50, 3.96),
    align(center)[#small[*高权限编译核*]\ #tiny[`compiler_svc`\ 持环境写计费权]],
    bg: warn.lighten(88%), c: warn)

  line((2.28, 3.41), (4.30, 3.41), stroke: 0.85pt + warn, mark: arrow(warn))
  content((3.29, 3.72), anchor: "center", tiny(text(fill: warn)[传目标路径]))
  content((3.29, 3.08), anchor: "center", tiny(text(fill: warn)[`billing.log`]))

  unit(draw, (0.20, 1.50), (6.50, 2.52),
    align(center)[#tiny[*内核查验 `/etc/billing.log` 的 ACL 清单*\
      仅核对调用进程 `compiler_svc` 含 `w` 权限即放行]],
    bg: white, c: warn)

  line((5.40, 2.86), (5.40, 2.52), stroke: 0.85pt + warn, mark: arrow(warn))

  unit(draw, (0.20, 0.24), (6.50, 1.22),
    align(center)[#tiny(text(fill: warn)[*越权后果*\ 编译产物覆写核心计费日志，高权限服务沦为攻击跳板])],
    bg: warn.lighten(90%), c: warn)

  line((3.35, 1.50), (3.35, 1.22), stroke: 0.85pt + warn, mark: arrow(warn))

  // 右栏：Capability 显式持证调用免疫攻击（x = 7.26..13.96）
  rect((7.26, 0.08), (13.96, 4.60), radius: 0.12, fill: ok.lighten(96%), stroke: 0.9pt + ok)
  content((10.61, 4.30), anchor: "center", text(fill: ok)[*按行存储 Capability 与显式持证免疫*])

  unit(draw, (7.46, 2.86), (9.68, 3.96),
    align(center)[#small[*调用者凭证表*]\ #tiny[持 `cap(a.out)`\ 无计费写句柄]],
    bg: white, c: ink)

  unit(draw, (11.42, 2.86), (13.76, 3.96),
    align(center)[#small[*编译服务进程*]\ #tiny[废路径环境权限\ 专户专用分句柄]],
    bg: ok.lighten(88%), c: ok)

  line((9.68, 3.41), (11.42, 3.41), stroke: 0.85pt + ok, mark: arrow(ok))
  content((10.55, 3.72), anchor: "center", tiny(text(fill: ok)[显式传句柄]))
  content((10.55, 3.08), anchor: "center", tiny(text(fill: ok)[`out_cap`]))

  unit(draw, (7.46, 1.50), (13.76, 2.52),
    align(center)[#tiny[*客体指认与访问授权合二为一*\
      编译产物仅写入 `out_cap`，服务 `billing_cap` 专供记账]],
    bg: white, c: ok)

  line((12.59, 2.86), (12.59, 2.52), stroke: 0.85pt + ok, mark: arrow(ok))

  unit(draw, (7.46, 0.24), (13.76, 1.22),
    align(center)[#tiny(text(fill: ok)[*免疫根源*\ 消除环境权限，调用者无计费写句柄则绝无越权可能])],
    bg: ok.lighten(90%), c: ok)

  line((10.61, 1.50), (10.61, 1.22), stroke: 0.85pt + ok, mark: arrow(ok))
})
