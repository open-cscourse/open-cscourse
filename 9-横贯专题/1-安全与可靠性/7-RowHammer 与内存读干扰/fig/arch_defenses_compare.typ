// 四类开放设计架构级 RowHammer 防护范式：机理、存储与安全保证权衡
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 7.8), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 7.40), anchor: "center", text(fill: accent)[开放设计架构级防护范式对比])

  rect((0.4, 3.95), (8.6, 7.00), radius: 0.12, fill: blue_bg, stroke: 0.85pt + blue)
  content((4.5, 6.58), anchor: "center", text(fill: blue)[1. PARA：无状态概率补刷])
  content((4.5, 5.25), anchor: "center", small[
    关行以独立概率 $p$ 补刷邻行\
    零 SRAM，免疫表挤出\
    漏防界 $(1-p)^(N_"RH") <= e^(-p N_"RH")$\
    $N_"RH" = 4.8$K 附加刷新约 4.65%
  ])

  rect((9.0, 3.95), (17.2, 7.00), radius: 0.12, fill: green_bg, stroke: 0.85pt + green)
  content((13.1, 6.58), anchor: "center", text(fill: green)[2. Graphene：紧凑流计数])
  content((13.1, 5.25), anchor: "center", small[
    $k = floor(W_max / T)$ 槽位 + `spill`\
    $(k+1) dot "spill" <= W_max => "spill" < T$\
    达标行永久驻留，确定性零漏报\
    单秩仅约 41 KiB（省 75 倍）
  ])

  rect((0.4, 0.35), (8.6, 3.45), radius: 0.12, fill: orange_bg, stroke: 0.85pt + orange)
  content((4.5, 3.02), anchor: "center", text(fill: orange)[3. Hydra 与 DDR5 RFM / PRAC])
  content((4.5, 1.68), anchor: "center", small[
    Hydra：行计数存 DRAM + 片上缓存\
    扩展至极低 $N_"RH"$ 且仅数十 KiB\
    RFM 显式交出补刷时隙\
    PRAC 行内原位计数 + `ABO` 退避
  ])

  rect((9.0, 0.35), (17.2, 3.45), radius: 0.12, fill: white, stroke: 0.85pt + accent)
  content((13.1, 3.02), anchor: "center", text(fill: accent)[4. BlockHammer 与 RRS])
  content((13.1, 1.68), anchor: "center", small[
    BlockHammer：双布隆过滤器限速\
    计入 $t_"ON"$ 防 RowPress，免查拓扑\
    RRS：达阈值前随机互换物理行\
    结合软件保护行形成纵深防御
  ])
})
