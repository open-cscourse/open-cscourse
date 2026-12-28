# 流片准备与成本核算

在第 3.6.1 节至第 3.6.4 节中，我们依次掌握了工艺设计套件（PDK）与标准单元库建模、寄存器传输级（RTL）设计仿真、覆盖率驱动功能验证，以及逻辑综合与布局布线（Place and Route）生成时序收敛物理版图的完整方法。当后端静态时序裕量转正后，工程团队即将迈向芯片研发最具不可逆代价的里程碑，即“流片”（Tape-out，源于早期将版图多边形写入磁带移交晶圆代工厂制作光刻掩膜版的历史称谓）。一旦耗资数百万至数千万美元的全套电子束光刻掩膜版启动刻写，哪怕版图残留一处线距违例、一处工程变更修补引入的布尔偏差，或缺失在晶圆探针台上筛除随机尘埃缺陷的测试结构，都会招致数月工期延误与巨额重新制版（Re-spin）损失。与此同时，硅片能否商业落地并具备系统竞争力，还取决于晶圆良率经济学、存储与逻辑面积预算以及无水分的性能能效核算。建立流片前的零违例终审防线，并打通制造成本、面积构成与诚实品质因数的定量核算体系，正是本小节的核心任务。

为确保跨阶段分析的严谨可复现，此处先行确立三点口径。第一，流片交付的标准物理载体是记录各层光刻多边形坐标的二进制版图文件，传统工业标准采用图形数据系统版图格式（Graphic Data System II，简称 GDSII），百亿晶体管级先进芯片则普遍采用分层整数压缩、体积缩减十倍以上的开放艺术系统交换标准（Open Artwork System Interchange Standard，简称 OASIS）；第二，必须严格区分投产前核验“设计本身是否存在逻辑缺陷”的功能验证（第 3.6.3 节）与晶圆下线后逐颗筛查“物理裸片是否落入随机制造缺陷”的制造测试；第三，配套代码 `code/tapeout_economics.py` 为剥离商业保密报价的教学示意模型，用纯 Python 实现了扫描链固定型粘连故障测试模拟、`300 mm` 晶圆裸片切割与负二项式良率核算、单芯片对比多芯粒成本推演、面积预算以及诚实性能指标审计。全节循四步脉络推进，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。围绕物理版图交付制版前的零违例终审与晶圆制造成本、面积及性能能效定量核算这一核心问题，依次展开物理与逻辑签核及扫描链可测试性设计、晶圆切割良率定律与流片经济学、等效门数与片上存储主导的面积预算边界，以及拆解宣传陷阱的同口径诚实性能能效评估规范。](fig/roadmap.svg){width=94%}

第一部分将梳理 `GDSII / OASIS` 交付前必须清零的物理、逻辑与电学签核清单，剖析等离子体刻蚀天线效应与化学机械抛光冗余金属均匀填充机理，阐明版图与原理图一致性检查及工程变更单后的形式等价性证明，并拆解扫描链配合自动测试图形生成及存储器内建自测试的可测试性设计原理。

第二部分将建立晶圆良率物理模型与流片经济学，对比全套光刻掩膜一次性工程费用与多项目晶圆拼车流片的盈亏平衡量，推导 `300 mm` 晶圆扣除边缘损失的总裸片数几何公式与缺陷聚类负二项式良率定律，揭示大芯片成本随面积超线性陡增的根源并引出第 3.6.6 节芯粒解耦动机。

第三部分将定量拆解芯片面积四大构成，引入以最小二输入与非门为基准跨工艺归一化的等效门数（`kGE`），剖析 `6T` 静态随机存取存储器（SRAM）位单元微缩放缓导致片上缓存占现代芯片过半面积的现象，给出布局利用率膨胀系数与焊盘受限对比核心受限边界判定准则。

第四部分将建立性能、面积效率与能量效率的诚实系统工程核算规范，明确乘加峰值算力与端到端有效吞吐率、算力密度及每瓦能效（或每操作皮焦耳能耗）的定义，拆解混报稀疏低位宽、裁剪分母面积与跨电压频率角拼接三大失真陷阱，确立同工艺、同面积与单工作点的评估标尺。

读完本小节，读者应当能够说明 `DRC`（含天线效应与金属密度填充）、`LVS`、`LEC`、`ERC / IR / EM` 与 `DFT`（扫描链与 `MBIST`）各自防范的失效模式；能够运用 `300 mm` 晶圆 `DPW` 公式与负二项式良率模型核算良片硅成本、拼车流片平衡点与多芯粒收益；能够基于等效门数、`SRAM` 面积效率、布局利用率与焊盘间距完成裸片面积预算并判定受限形态；能够识别白皮书中的跨角拼接与面积裁剪陷阱，并按同口径单工作点规范审计综合品质因数（正文末尾附有简明参考解答，供学完对照自检）。

## 流片前物理签核与可测试性设计清单

物理设计完成详细布线与静态时序收敛（第 3.6.4 节）后，版图数据库在交付制版前必须经历独立签核工具（商业标杆包括 Siemens Calibre、Synopsys Formality 及 Cadence Pegasus，开源生态对应 Magic 与 KLayout）执行的“签核”（Signoff）终审。签核要求所有硬性规则违例严格清零，下表汇总了五大终审关卡的比对基准与物理防线。

| 终审关卡类别 | 核心核验输入与比对基准 | 重点拦截的制造或电路失效隐患 | 典型后端修复手段 |
|---|---|---|---|
| 设计规则检查（DRC） | 版图多边形对比晶圆厂光刻工艺规则集 | 线距短路、通孔包边不足、刻蚀天线电荷击穿栅氧、`CMP` 抛光高低塌陷 | 拆线重布、跨高层跳线或插反偏二极管、自动均匀填充冗余金属块 |
| 版图与原理图一致性（LVS） | 版图多边形提取晶体管图对比签核门级网表 | 电源地或信号意外短接、开路漏连、引脚错接及晶体管宽长比失配 | 定位几何短接点或开路缺口，修正连线与阱接触孔直至图同构成立 |
| 逻辑形式等价性（LEC） | 经时序修复、插扫描链与 `ECO` 的终版网表对比黄金 `RTL` | 后端网表补丁、扫描链拼接或单元替换意外篡改布尔逻辑功能 | 用布尔可满足性反例定位不等价锥区，修正补丁免跑漫长门级仿真 |
| 电学规则与压降电迁移（ERC / IR / EM） | 含三维寄生 `RC` 的供电信号网表配合翻转电流波形 | 悬空栅漏电、多驱动争用、闩锁效应、瞬态压降致时序崩溃、电迁移断路 | 补齐阱接触单元与高低电平绑定单元，加密供电条带与去耦电容 |
| 可测试性设计（DFT） | 插入扫描触发器 `SDFF` 与 `MBIST` 后的测试网表及故障集 | 随机制造尘埃引起内部节点粘连或存储位失效，且无法从外部引脚检出 | 串接扫描链运行 `ATPG` 生成高覆盖向量，配置 `SRAM` 自检与冗余替换 |

第一道物理防线是“设计规则检查”（Design Rule Check，简称 DRC），如下图所示。除最小线宽、线距与通孔包边外，终审重点治理两项决定良率的后道工艺效应。其一是“天线效应”（Antenna Effect），在等离子体干法刻蚀（Plasma Etching）中层金属线时，若长金属线已连上底层金属氧化物半导体场效应晶体管（MOSFET）仅约 `1 nm` 厚的脆弱栅极绝缘层，而上游驱动管的源漏泄放通路尚未通过更高层金属连通，裸露长金属线便会收集等离子体游离电荷；一旦金属面积与栅氧面积之比（天线比）超限，积累静电压将击穿栅氧造成永久漏电。后端通过在栅极前打通孔跳上最后刻蚀的最高层金属（Metal Jumper），或就近插入平时反偏截止、刻蚀期借强辐射漏电泄放电荷的天线保护二极管（Tie-down Diode）予以根治。其二是“化学机械抛光”（Chemical Mechanical Planarization，简称 CMP）平坦度控制，十余层铜互连每层电镀后均需研磨平整以供下一层超浅焦深光刻机对焦；若局部金属密集而邻区大片留白，软铜与硬介质研磨速率差异会引发碟形凹陷（Dishing），造成上层断路。故流片前须在各层空白区自动填入悬浮“冗余金属填充块”（Dummy Metal Fill），使任意窗口内的局部金属密度落在均匀窗口（如 `20%` 至 `80%`）内，并在填充后重提边缘耦合寄生电容复核静态时序。

![流片前物理、一致性、形式等价与电学签核关卡及可测试性设计（扫描链 ATPG 与 MBIST）原理图。左栏展示 GDSII 交付前依次清零 DRC（含防刻蚀电荷击穿栅氧的天线规则与防抛光塌陷的 CMP 冗余金属填充）、LVS 版图网表图同构比对、LEC 形式等价证明以及 ERC、动态压降与电迁移寿命终审；右栏展示将内部触发器替换为带多路器的扫描触发器 SDFF 串成移位寄存器链，经移入、单拍捕获与移出三步检出粘连故障，并配合 MBIST 完成片上 SRAM 全速自检与冗余修复。](fig/signoff_and_dft.svg){width=94%}

第二道与第三道防线锁定版图、门级网表与黄金 `RTL` 三者严丝合缝。“版图与原理图一致性检查”（Layout Versus Schematic，简称 LVS）从版图多边形有源区与多晶硅交叠关系反向识别每颗物理晶体管及其宽长比，顺通孔还原连通图，并用图同构算法与签核门级网表逐节点核对。而“逻辑形式等价性检查”（Logical Equivalence Checking，简称 LEC）则专职拦截网表后期改动引入的逻辑偏差。流片前夕，工程师常为收敛残余时序或修补微小功能缺陷而下达“工程变更单”（Engineering Change Order，简称 ECO），调用预埋的备用逻辑门（Spare Cells）仅改顶层金属连线打补丁。`LEC` 以内部寄存器和主端口为关键切分点，把全片拆为数十万个独立纯组合逻辑锥，调用二叉决策图（BDD）与布尔可满足性求解器（SAT Solver）在数学上穷尽证明终版网表与黄金 `RTL` 对一切输入组合 `100%` 等价，彻底免除门级仿真漏测向量的隐患。

第四道防线涵盖“电学规则检查”（Electrical Rule Check，简称 ERC）及动态压降与电迁移终审。`ERC` 排查悬空输入栅、多驱动短接，并核验衬底与 N 阱接触单元（Well Tap）最大间距以防止寄生可控硅正反馈触发大电流“闩锁效应”（Latch-up）；功耗完整性工具则按皮秒步长校核最恶劣并发翻转下的动态电压降（Dynamic `IR Drop`）与交直流电迁移（`EM`）十年寿命裕度。

通过上述四关仅证明“设计图纸无误”，而晶圆制造总会随机落入亚微米尘埃或金属空洞。若芯片仅留数十个正常功能引脚，外部“自动测试设备”（Automated Test Equipment，简称 ATE，即晶圆探针台与成品测试机）面对片内数百万颗深埋触发器（状态空间达 $2^{10^6}$ 量级），根本无法在数秒测试预算内控制深层节点状态或观测内部故障结果。因此，所有量产数字芯片均须植入第五道防线，即“可测试性设计”（Design for Testability，简称 DFT）[^bushnell-dft]。

[^bushnell-dft]: 数字芯片固定型粘连故障建模、全扫描链可测试性架构、自动测试图形生成算法以及存储器内建自测试 `March` 序列的完整理论，参见 Michael L. Bushnell 与 Vishwani D. Agrawal 合著《Essentials of Electronic Testing for Digital, Memory and Mixed-Signal VLSI Circuits》，Springer 出版。

如前图右栏所示，`DFT` 对数字逻辑与片上存储分别部署扫描链与内建自测试。针对数字逻辑，综合器将全片普通边沿 D 触发器替换为前端带二选一多路器的“扫描触发器”（Scan D Flip-Flop，简称 SDFF）。多路器受全局“扫描使能引脚”（Scan Enable，简称 SE）控制，`SE = 0` 时接入正常组合逻辑输出 `D` 执行常规功能；`SE = 1` 时切入扫描输入 `SI`，将前级 `SDFF` 输出 `Q` 依次串接至后级 `SI`，把全片百万颗内部触发器连成直通外部 `SI / SO` 引脚的移位寄存器链，即“扫描链”（Scan Chain）。测试机台按三步节拍把深层时序测试降维为纯组合逻辑测试，第一步令 `SE = 1` 打入 $N_{\text{ff}}$ 拍移位时钟，将测试向量串行移入全部内部触发器（实现完全可控）；第二步令 `SE = 0` 仅打 `1` 拍功能时钟（若连打两拍全速脉冲则可筛查过渡延迟故障，称实速测试 At-speed Test），并行捕获组合逻辑输出；第三步令 `SE = 1` 打入 $N_{\text{ff}}$ 拍移位时钟，将捕获状态串行移出至 `SO` 比对（实现完全可观测），同时流水化移入下一测试向量。

工业界将物理短路断路抽象为节点永久固定在 `0` 或 `1` 的“固定型粘连故障”（Stuck-at-0 / Stuck-at-1 Fault，简称 SA0 / SA1），由“自动测试图形生成”（Automatic Test Pattern Generation，简称 ATPG）工具反向搜索能激活故障反相值并敏化传播至扫描触发器的紧凑向量集（量产要求覆盖率逾 `99%`）。由于扫描移位期全片触发器翻转率高达约 `50%`（远高于功能模式的 `10%` 至 `15%`），工程上常将长链拆为数百条短链配片上解压缩电路，并降低移位时钟频率以防瞬态大压降损毁良片。配套代码 `code/tapeout_economics.py` 中的 `simulate_scan_atpg` 模拟了该流程。

```python
def simulate_scan_atpg(comb_net, n_ff, test_vectors, faults):
    """模拟扫描链串行移入、单拍捕获与移出流程，统计 ATE 周期数并核算固定型粘连故障覆盖率。"""
    def run_vector(vec, fault=None):
        reg = list(vec)  # SE=1 经过 n_ff 拍串行移入后的内部触发器状态
        return list(comb_net(reg, fault))  # SE=0 施加 1 拍功能时钟捕获组合逻辑输出

    golden_outs = [run_vector(v, None) for v in test_vectors]
    detected = []
    for flt in faults:
        if any(run_vector(v, flt) != g for v, g in zip(test_vectors, golden_outs)):
            detected.append(flt)
    # 流水化移出与下一向量移入重叠，首向量移入 n_ff 拍，每向量捕获 1 拍加移出 n_ff 拍
    ate_cycles = n_ff + len(test_vectors) * (1 + n_ff)
    cov = round(len(detected) / len(faults), 4) if faults else 1.0
    return {"ate_cycles": ate_cycles, "detected_count": len(detected),
            "total_faults": len(faults), "fault_coverage": cov}
```

如 `code/test.py` 实测所示，对含 `3` 颗内部触发器、共 `14` 处内部节点 `SA0 / SA1` 故障的时序子电路，串成 `3` 级扫描链后仅需 `4` 组 `ATPG` 向量，经流水化移入移出共 `3 + 4 × (1 + 3) = 19` 拍测试时钟，即可 `100.0%` 检出全部 `14` 处粘连故障。针对无法拆插扫描触发器的高密度 `SRAM` 硬宏，片内则植入“存储器内建自测试”（Memory Built-In Self-Test，简称 MBIST）硬件状态机，在探针台上按全速时钟自主执行 `March C-`（复杂度 $10 N$）升降序交替读写遍历，筛出位粘连与耦合故障，并即刻烧写片上电熔丝（eFuse）启用预留的冗余行列替换损坏地址（详见第 9.1.8 节），大幅挽救大容量存储芯片良率。

## 晶圆良率物理模型与流片经济学

移交 `GDSII / OASIS` 版图后，芯片单价 $C_{\text{unit}}$ 由总出货量 $N_{\text{vol}}$ 均摊的“一次性工程费用”（Non-Recurring Engineering，简称 NRE）与单颗可变制造成本（合格裸片硅成本 $C_{\text{good\_die}}$、封装成本 $C_{\text{pkg}}$ 及机台测试成本 $C_{\text{test}}$）叠加决定，满足下式。

$$C_{\text{unit}}(N_{\text{vol}}) = \frac{C_{\text{NRE}}}{N_{\text{vol}}} + C_{\text{good\_die}} + C_{\text{pkg}} + C_{\text{test}}$$

除商业电子设计自动化（EDA）席位授权与高速接口硬核知识产权（IP）费用外，$C_{\text{NRE}}$ 最刚性的支出是全套光刻掩膜版制版费（Full Mask Set）。现代芯片需经历 `40` 至 `80` 余道光刻，成熟 `130 nm / 180 nm` 全套掩膜约数万至十余万美元，`28 nm` 升至约 `80` 万至 `150` 万美元，而动用极紫外光刻（EUV）与多重曝光的 `5 nm / 3 nm` 节点全掩膜及流片启动费高达 `1500` 万至 `3000` 万美元以上。为赋能仅需数十颗样片的教学科研与早期原型验证，代工厂定期开设“多项目晶圆”（Multi-Project Wafer，简称 MPW，俗称拼车流片 Shuttle Run），如下图所示。光刻机单次步进扫描的最大矩形曝光场（Reticle Limit）标准尺寸约为 `26 mm × 33 mm`（`858 mm²`）；`MPW` 将数十个独立设计拼入同一公共曝光场内按面积分摊制版费（分摊后仅数万美元，开源 `Tiny Tapeout` 更压至数百美元），交付 `40` 至 `100` 颗样片。产品定型量产时则必须转为独占整个曝光场的“专用全掩膜流片”（Dedicated Full-Mask Run）。

![300 mm 晶圆几何切割模型、缺陷聚类良率定律、MPW 对比专用全掩膜 NRE 摊薄与四芯粒解耦经济学图。左栏展示 300 mm 圆形晶圆扣除边缘禁区后的矩形裸片切割网格、边缘残缺废片几何修正公式、负二项式缺陷聚类良率模型以及 MPW 拼车与专用全掩膜在 8013 颗出货量处的盈亏平衡关系；右栏定量对比单颗 600 mm² 巨型芯片（良率 57.87%，单颗硅成本 321.49 美元）与拆分为 4 颗 162 mm² 小芯粒（良率跃升至 85.40%，计入 28 美元先进合封费后总成本降至 232.20 美元，净省 27.8%）的超线性成本拐点。](fig/wafer_yield_economics.svg){width=94%}

如 `code/tapeout_economics.py` 中 `compute_nre_breakeven` 实测所示，若某芯片 `MPW` 拼车启动费 `$35,000`、增购样片单颗 `$420`，而专用全掩膜 `NRE` 为 `$3,200,000`、量产单颗可变成本 `$25`，则盈亏平衡出货量为 $\lceil (3200000 - 35000)/(420 - 25)\rceil = 8013$ 颗。仅产 `1,000` 颗时专用掩膜单颗均摊高达 `$3,225.00`，而百万颗量产时掩膜均摊仅 `$3.20`，总单价骤降至 `$28.20`！

在专用掩膜量产下，单颗合格裸片硅成本 $C_{\text{good\_die}}$ 取决于标准直径 $d = 300\ \text{mm}$ 硅晶圆加工总价 $C_{\text{wafer}}$ 与每片切出的合格裸片数，分两步定量推导[^hennessy-patterson]。

[^hennessy-patterson]: 圆形晶圆矩形裸片边缘几何损失公式、泊松与负二项式晶圆制造良率定律及芯片面积超线性成本经济学模型，参见 John L. Hennessy 与 David A. Patterson 合著《Computer Architecture, A Quantitative Approach》（第 6 版）第 1 章，Morgan Kaufmann 出版。

第一步估算“每片晶圆总裸片数”（Dies Per Wafer，简称 DPW）。扣除晶圆外圈机械夹持边缘禁区 $e_{\text{edge}}$（典型 `3.0 mm`）得有效直径 $d_{\text{eff}} = d - 2 e_{\text{edge}} = 294.0\ \text{mm}$；再从有效圆面积除以单颗裸片步进面积 $A$（已含划片槽宽度）的商中，减去沿圆周 $\pi d_{\text{eff}}$ 被弧边截断的矩形裸片对角投影损失 $\sqrt{2A}$，向下取整即得经典解析 `DPW` 公式。

$$\text{DPW}(A) \approx \left\lfloor \frac{\pi (d_{\text{eff}} / 2)^2}{A} - \frac{\pi d_{\text{eff}}}{\sqrt{2 A}} \right\rfloor$$

第二步推导“晶圆制造良率”（Wafer Yield，记作 $Y$）。设单位面积平均致命点缺陷数为缺陷密度 $D_0$（惯用单位 $\text{defects/cm}^2$，代入以 $\text{mm}^2$ 计的面积 $A$ 时须换算 $1\ \text{cm}^2 = 100\ \text{mm}^2$）。若点缺陷在空间完全均匀独立分布，零缺陷概率服从“泊松良率模型” $Y_{\text{Poisson}}(A) = e^{-D_0 A}$。但真实产线缺陷存在空间团簇效应（扎堆毁掉少数裸片反而令其余区域更洁净），泊松模型对大芯片过于悲观；半导体工业普遍采用引入聚类参数 $\alpha > 0$（先进逻辑产线通常 $\alpha \in [2, 5]$，$\alpha \to \infty$ 退化为泊松，$\alpha = 1$ 特化为 `Bose-Einstein` 模型）的“负二项式良率模型”（Negative Binomial Yield Model）。

$$Y_{\text{NB}}(A) = \left(1 + \frac{D_0 A}{\alpha}\right)^{-\alpha}$$

每片晶圆产出的“有效合格良片数”（Good Dies Per Wafer，简称 GDPW）为 $\text{GDPW} = \text{DPW}(A) \cdot Y_{\text{NB}}(A)$，单颗合格裸片硅成本 $C_{\text{good\_die}} = C_{\text{wafer}} / \text{GDPW}$ 由此揭开支配大算力芯片演进的核心规律，即**单颗良片成本随裸片面积超线性陡增**！面积翻倍不仅令晶圆切出基数减半、边缘废片占比攀升，更令良率 $Y_{\text{NB}}(A)$ 呈高次幂滑坡。下表列出了 `$16,000` 的 `300 mm` 晶圆（$d_{\text{eff}} = 294\ \text{mm}$，$D_0 = 0.10\ /\text{cm}^2$，$\alpha = 3.0$）在四档面积下的成本跳变，面积从 `75.0 mm²` 增 `8` 倍至 `600.0 mm²` 时，单颗硅成本竟暴涨 **`15.47` 倍**！

| 单颗裸片面积 $A$ | 晶圆总切出数 `DPW` | 负二项式良率 $Y_{\text{NB}}$ | 每片晶圆良片数 `GDPW` | 单颗合格裸片硅成本 | 单位有效硅面积单价 |
|---|---|---|---|---|---|
| `75.0 mm²`（中型 SoC） | `829` 颗 | `92.86%` | `769.81` 颗 | `$20.78` | `$0.277 / mm²` |
| `162.0 mm²`（计算芯粒） | `367` 颗 | `85.40%` | `313.43` 颗 | `$51.05` | `$0.315 / mm²` |
| `300.0 mm²`（大型 GPU） | `188` 颗 | `75.13%` | `141.25` 颗 | `$113.28` | `$0.378 / mm²` |
| `600.0 mm²`（巨型单芯片） | `86` 颗 | `57.87%` | `49.77` 颗 | `$321.49` | `$0.536 / mm²` |

若将 `600.0 mm²` 巨型单芯片解耦切分为 `4` 颗同构计算“芯粒”（Chiplet），即便计入 `8%` 裸片间互连面积开销（单颗 `162.0 mm²`）与 `$28.00` 先进封装费，经济账依然显著占优。配套代码 `code/tapeout_economics.py` 中的 `evaluate_wafer_and_chiplet_cost` 定量核算了这一收益。

```python
def evaluate_wafer_and_chiplet_cost(
    mono_area_mm2, wafer_d_mm=300.0, edge_excl_mm=3.0, wafer_cost_usd=16000.0,
    d0_per_cm2=0.10, alpha=3.0, n_chiplets=4, d2d_overhead=0.08, pkg_extra_usd=28.0,
):
    """核算 300 mm 晶圆总裸片数、负二项式聚类良率，并对比单颗大芯片与多芯粒解耦制造成本。"""
    d_eff = wafer_d_mm - 2.0 * edge_excl_mm

    def die_metrics(area_mm2):
        dpw = int(math.pi * (d_eff / 2.0) ** 2 / area_mm2 - math.pi * d_eff / math.sqrt(2.0 * area_mm2))
        a_cm2 = area_mm2 / 100.0
        y_nb = (1.0 + d0_per_cm2 * a_cm2 / alpha) ** (-alpha)
        y_pois = math.exp(-d0_per_cm2 * a_cm2)
        gdpw = dpw * y_nb
        return {"area_mm2": round(area_mm2, 2), "dpw": dpw, "yield_nb": round(y_nb, 4),
                "yield_poisson": round(y_pois, 4), "gdpw": round(gdpw, 2),
                "good_die_usd": round(wafer_cost_usd / gdpw, 2)}

    mono = die_metrics(mono_area_mm2)
    chiplet_area = (mono_area_mm2 / n_chiplets) * (1.0 + d2d_overhead)
    chip = die_metrics(chiplet_area)
    chiplet_total_usd = round(n_chiplets * chip["good_die_usd"] + pkg_extra_usd, 2)
    saving_ratio = round(1.0 - chiplet_total_usd / mono["good_die_usd"], 4)
    return {"monolithic": mono, "chiplet": chip,
            "chiplet_assembled_usd": chiplet_total_usd, "cost_saving_ratio": saving_ratio}
```

如前图右栏与 `code/test.py` 所示，`162.0 mm²` 小芯粒良率从 `57.87%` 跃升至 `85.40%`，单颗良片仅 `$51.05`；`4` 颗良片合封总成本为 $4 \times 51.05 + 28.00 = \$232.20$，较巨型单芯片净省 **`27.77%`**，同时突破了 `858 mm²` 单掩膜面积极限，直接引出第 3.6.6 节芯粒与异构集成架构。

## 芯片面积构成与存储逻辑密度定量核算

既然裸片面积 $A$ 经良率杠杆剧烈支配着单颗成本，架构师在冻结微结构前就必须精准预算整颗硅片的四大物理板块，即标准单元逻辑区、片上 `SRAM` 硬宏区、模拟与高速物理层接口硬宏区（如锁相环 `PLL`、内存接口 `DDR / HBM PHY` 及串并转换器 `SerDes`），以及四周输入输出焊盘环（I/O Pad Ring），如下图所示。

![焊盘受限对比核心受限芯片边界、等效门数归一化、布局利用率膨胀与片上 SRAM 面积主导效应图。左栏对比外围 144 颗焊盘周长撑大裸片边长造成内部留白浪费的焊盘受限微控制器（5.20 mm²），与内部高密度计算存储核心撑大边长的核心受限人工智能加速器（26.94 mm²）；右栏展示该加速器 23.91 mm² 核心区内片上 SRAM 硬宏高达 59.3% 的面积占比、标准单元等效门数 kGE 跨工艺归一化方法以及 72% 布局利用率预留布线与缓冲空间的物理膨胀关系。](fig/die_area_budget.svg){width=94%}

第一板块是标准单元逻辑面积与“等效门数”（Gate Equivalent，简称 GE）归一化。为剥离工艺微缩红利、跨代际纯粹度量数字微结构规模，工程界统一以同工艺库中最小驱动档位二输入与非门（`NAND2_X1`，含 `4` 颗晶体管）的单元面积 $A_{\text{NAND2\_X1}}$ 为基准，定义纯标准单元总面积 $A_{\text{std\_raw}}$ 的等效门数为 $N_{\text{GE}} = A_{\text{std\_raw}} / A_{\text{NAND2\_X1}}$，常以千门（`kGE`）或百万门（`MGE`）计（如精简 `32` 位 `RISC-V` 微控制器核约 `15` 至 `30 kGE`，乱序超标量核则达数 `MGE`）。由于标准单元若排满 `100%` 将堵死后续数万颗时钟树缓冲器、保持延迟缓冲器与绕线轨道，预算时必须除以实际“布局利用率”（Placement Utilization，记作 $\eta_{\text{util}}$，控制在 `65%` 至 `80%`），即实际布局占地 $A_{\text{std\_placed}} = A_{\text{std\_raw}} / \eta_{\text{util}}$。

第二板块是片上 `SRAM` 硬宏面积及其先进节点主导效应。总容量 $C_{\text{bits}}$ 比特的 `SRAM` 硬宏除包含六晶体管位单元（`6T` Bitcell）裸阵列外，还须集成行译码器、字线驱动、模拟差分灵敏放大器与冗余自测试外围，裸位阵列占硬宏外框的比例称为“存储宏面积效率” $\eta_{\text{sram}}$（通常为 `65%` 至 `80%`）。更关键的物理拐点在于，进入 `7 nm` 至 `3 nm` 世代后，数字逻辑门仍保持每代约 `1.5` 至 `1.7` 倍微缩，而 `6T SRAM` 位单元受低压读写静态噪声裕度与阈值涨落制约，微缩已严重放缓（如 `5 nm` 至 `3 nm` 改进版高密度位单元徘徊在 `0.021 um²` 附近）[^sram-scaling]。逻辑快缩而存储慢缩的剪刀差，导致现代处理器与智能加速器中**片上 `SRAM` 硬宏往往占据核心面积的 `50%` 至 `70%`**！

[^sram-scaling]: 先进鳍式场效应管（FinFET）与全环绕栅极纳米片（GAA）节点下数字逻辑与 `6T SRAM` 位单元微缩分叉的实测工业数据，参见台积电与三星发表于国际电子器件会议（`IEDM`）及国际固态电路会议（`ISSCC`）的 `5 nm / 3 nm` 工艺技术报告。

第三与第四板块共同划定“焊盘受限”（Pad-limited）与“核心受限”（Core-limited）几何边界。外围键合焊盘需容纳静电放电保护大管与机械键合间距 $p_{\text{pad}}$（典型 `45` 至 `60 um`）及环高 $h_{\text{pad}}$（`120` 至 `180 um`），高速 `SerDes / PHY` 亦依赖难微缩的厚栅氧模拟器件。方形裸片四周排布 $N_{\text{pad}}$ 颗焊盘要求内边长至少为 $L_{\text{pad}} = \lceil N_{\text{pad}} / 4 \rceil p_{\text{pad}}$，而内部核心总面积 $A_{\text{core}}$ 要求内边长至少为 $\sqrt{A_{\text{core}}}$，裸片最终外边长由下式锁定。

$$L_{\text{die}} = \max\left( \left\lceil \frac{N_{\text{pad}}}{4} \right\rceil \cdot p_{\text{pad}},\ \sqrt{A_{\text{std\_placed}} + A_{\text{sram}} + A_{\text{phy}}} \right) + 2 h_{\text{pad}}$$

当焊盘周长大于核心边长时，芯片呈前图左栏左侧的**焊盘受限形态**，内部留下空白硅面积浪费（可改用倒装球栅阵列封装或以高速串行接口替代宽并行引脚）；反之则呈右侧的**核心受限形态**。配套代码 `code/tapeout_economics.py` 中的 `budget_die_area` 完成了两类芯片的定量核算。

```python
def budget_die_area(
    kge, nand2_um2, util, sram_mib, bitcell_um2, sram_eff,
    io_pads, pad_pitch_um, pad_ring_h_um, phy_hard_mm2=0.0,
):
    """由等效门数 kGE、SRAM 容量与外围焊盘数核算芯片总面积，并判定焊盘受限或核心受限边界。"""
    logic_raw_mm2 = (kge * 1000.0 * nand2_um2) / 1e6
    logic_placed_mm2 = logic_raw_mm2 / util
    sram_bits = sram_mib * 1024.0 * 1024.0 * 8.0
    sram_macro_mm2 = (sram_bits * bitcell_um2 / sram_eff) / 1e6
    core_req_mm2 = logic_placed_mm2 + sram_macro_mm2 + phy_hard_mm2
    core_edge_from_logic_mm = math.sqrt(core_req_mm2)
    pads_per_side = math.ceil(io_pads / 4.0)
    core_edge_from_pads_mm = (pads_per_side * pad_pitch_um) / 1000.0
    regime = "Pad-limited" if core_edge_from_pads_mm > core_edge_from_logic_mm else "Core-limited"
    die_edge_mm = max(core_edge_from_logic_mm, core_edge_from_pads_mm) + 2.0 * (pad_ring_h_um / 1000.0)
    die_area_mm2 = die_edge_mm ** 2
    return {"logic_placed_mm2": round(logic_placed_mm2, 3), "sram_macro_mm2": round(sram_macro_mm2, 3),
            "sram_share_of_core": round(sram_macro_mm2 / core_req_mm2, 4), "regime": regime,
            "die_edge_mm": round(die_edge_mm, 3), "die_area_mm2": round(die_area_mm2, 3)}
```

下表汇总了 `code/test.py` 中多引脚微控制器（`MCU`）与智能张量加速器（`AI NPU`）的面积预算账单。

| 预算分项参数 | 多引脚微控制器（MCU） | 智能张量加速器（AI NPU） | 物理核算说明 |
|---|---|---|---|
| 逻辑规模与 `NAND2_X1` 面积 | `120 kGE`（`0.80 um²` 节点） | `25,000 kGE`（`0.20 um²` 节点） | 纯单元面积 `0.096 mm²` 与 `5.000 mm²` |
| 布局后逻辑面积（利用率 `72%`） | `0.133 mm²` | `6.944 mm²` | 预留 `28%` 白区供时钟树、缓冲器与绕线 |
| 片上 `SRAM` 容量与硬宏面积 | `64 KiB` 对应 `0.090 mm²` | `32 MiB` 对应 `14.167 mm²` | 含外围开销，NPU 存储占核心高达 `59.25%` |
| 模拟与高速 `PHY` 硬宏面积 | `0.050 mm²` | `2.800 mm²` | 含锁相环或高速 `PCIe / LPDDR PHY` |
| 核心需求边长对比焊盘内边长 | `0.523 mm` < `1.980 mm` | `4.890 mm` > `2.000 mm` | MCU `144` 焊盘（`55 um` 距），NPU `160` 焊盘 |
| 受限形态与最终裸片总面积 | **焊盘受限**，**`5.198 mm²`** | **核心受限**，**`26.936 mm²`** | 外加双侧 `150 um` 焊盘环后的裸片总尺寸 |

## 性能、能效与综合品质因数的诚实核算

完成面积与成本核算后，还须在无水分的工程标尺下评估芯片性能、功耗与面积（PPA）提炼出的“品质因数”（Figure of Merit，简称 FoM）。与第 5.2 节屋顶线（Roofline）模型衔接，芯片级核心指标包含三大支柱。第一支柱是“峰值算力”与“端到端有效吞吐率”，每颗硬件“乘加器”（Multiply-Accumulate，简称 MAC）单拍完成一次乘法加一次累加，行业统一计为 **`2` 次基础运算**；故含 $N_{\text{MAC}}$ 颗乘加器、主频为 $f_{\text{clk}}$ 的芯片理论稠密峰值算力定义为 $P_{\text{peak}} = 2 \times N_{\text{MAC}} \times f_{\text{clk}}$，整数与浮点单位分别记作每秒万亿次运算（`TOPS`）或每秒万亿次浮点运算（`TFLOPS`），乘以受内存带宽与流水气泡制约的实际负载利用率 $\eta_{\text{arch}}$（常为 `30%` 至 `75%`）即得端到端有效吞吐率。第二支柱是映射单位算力硅成本的“面积效率” $P / A_{\text{die}}$（单位 $\text{TOPS/mm}^2$）。第三支柱是“能量效率” $E_{\text{power}} = P / W_{\text{total}}$（单位 $\text{TOPS/W}$）；由 $1\ \text{W} = 1\ \text{J/s}$ 可知，$1\ \text{TOPS/W} = 10^{12}\ \text{ops/J}$ 严格倒数等价于每操作能耗 `1` 皮焦耳（`1 pJ/op`），即 $E_{\text{op}}(\text{pJ/op}) = 1 / E_{\text{power}}(\text{TOPS/W})$。

审读学术论文与商业白皮书时，必须拆解下图左栏所示的三类典型“指标注水陷阱”[^horowitz-energy]。

[^horowitz-energy]: 现代 `CMOS` 工艺下算术运算、片上 `SRAM` 读写（高出算术数倍至十余倍）与片外 `DRAM` 访存（高出两至三个数量级）的物理能耗标尺，参见斯坦福大学 Mark Horowitz 发表于国际固态电路会议（`ISSCC`）的经典报告《Computing's Energy Problem (and what we can do about it)》。

![芯片宣传白皮书三大常见失真陷阱对比同口径诚实系统工程评估规范图。左栏拆解混报低位宽与 2 比 4 结构化稀疏倍率、分母裁剪仅除 6.25 mm² 裸乘加阵列漏计片上 SRAM 与外围互连（令面积效率虚高 8.0 倍），以及拿高压高频角算力拼凑 0.55 V 近阈值低频角能效（令能效虚高 6.4 倍）的失真手法；右栏展示在同一（0.85 V, 1.25 GHz）标称工作点、明确稠密 INT8 精度、完整 25.0 mm² 全芯片面积与 16.0 W 全片总功耗口径下的可复现评估基准。](fig/ppa_fom_audit.svg){width=94%}

第一类陷阱是**混报低位宽与结构化稀疏倍率**。`INT4` 乘法器面积能耗仅为 `INT8` 的约四分之一；而“二选四结构化稀疏”（`2:4` Sparsity）要求每 `4` 个权重至少含 `2` 个零值并将名义算力乘 `2`。隐去标签将稀疏或 `INT4` 数字直接对比稠密 `INT8 / FP16` 基线，会使账面峰值凭空翻升 `2` 至 `8` 倍。第二类陷阱是**裁剪面积分母**，算力仅除以占芯片四分之一的裸乘加阵列面积（如 `6.25 mm²`），剔除喂数必需的大容量片上 `SRAM` 与互连外围（全片 `25.0 mm²`），使 $\text{TOPS/mm}^2$ 人为夸大 `4` 倍以上。第三类陷阱是**跨电压频率角拼接与漏计访存功耗**，由动态功耗定律 $P_{\text{dyn}} = \alpha_{\text{sw}} C_{\text{load}} V_{\text{DD}}^2 f_{\text{clk}}$ 可知，把电压从满频点降至 `0.55 V` 近阈值区（第 3.6.6 节）虽令主频暴跌，能效却因 $V_{\text{DD}}^2$ 骤降而大涨；拿高压满频角报峰值算力、同时拼凑低压低频角报最高 `TOPS/W`（甚至漏计能耗远超算术单元的片上 `SRAM` 与片外 `DRAM` 功耗），制造了绝无可能同刻并存的虚假工作点。配套代码 `code/tapeout_economics.py` 中的 `audit_ppa_fom` 定量量化了上述虚高倍率。

```python
def audit_ppa_fom(
    n_mac, clk_ghz, arch_eff, full_die_mm2, power_w,
    array_only_mm2, lowv_clk_ghz, lowv_power_w, sparsity_claim=2.0,
):
    """按同口径单工作点核算诚实算力、面积效率与能效，并量化跨角拼接与裁剪面积导致的指标虚高倍率。"""
    peak_tops = (2.0 * n_mac * clk_ghz) / 1000.0
    sustained_tops = peak_tops * arch_eff
    honest_tops_per_mm2 = peak_tops / full_die_mm2
    honest_tops_per_w = peak_tops / power_w
    honest_pj_per_op = 1.0 / honest_tops_per_w
    inflated_tops = peak_tops * sparsity_claim
    inflated_tops_per_mm2 = inflated_tops / array_only_mm2
    lowv_peak_tops = (2.0 * n_mac * lowv_clk_ghz) / 1000.0
    inflated_tops_per_w = (lowv_peak_tops * sparsity_claim) / lowv_power_w
    return {"peak_tops": round(peak_tops, 2), "sustained_tops": round(sustained_tops, 2),
            "honest_tops_per_mm2": round(honest_tops_per_mm2, 3),
            "honest_tops_per_w": round(honest_tops_per_w, 3),
            "honest_pj_per_op": round(honest_pj_per_op, 4),
            "area_eff_inflation_x": round(inflated_tops_per_mm2 / honest_tops_per_mm2, 2),
            "energy_eff_inflation_x": round(inflated_tops_per_w / honest_tops_per_w, 2)}
```

如 `code/test.py` 所示，`16,384` 颗稠密 `INT8` 乘加器在单一标称点（`0.85 V, 1.25 GHz`、全片 `25.0 mm²`、全片总功耗 `16.0 W`、真实负载利用率 `64%`）下的诚实峰值为 `40.96 TOPS`、有效吞吐 `26.21 TOPS`、真实面积效率 `1.638 TOPS/mm²`、真实能效 `2.56 TOPS/W`（`0.3906 pJ/op`）；若套用 `2` 倍稀疏、仅除 `6.25 mm²` 阵列并拼接 `0.55 V` 低频角（`400 MHz, 1.60 W`），账面面积效率虚高 **`8.0` 倍**，能效亦虚高 **`6.4` 倍**！因此，严谨的系统工程评估必须恪守同工艺（`Iso-process`）、显式锁定精度稠密度、统一全芯片面积（`Iso-area`）及单一 $(V_{\text{DD}}, f_{\text{clk}})$ 工作点全片功耗（`Iso-power`）并同步声明批大小与端到端延迟的诚实规范。

## 本节核心问题参考解答

关于流片前五大签核与 `DFT` 防线的物理意义。掩膜制版耗资巨大且不可逆，`DRC` 除核验线宽线距外，靠高层跳线或反偏保护二极管防止等离子体刻蚀天线电荷击穿薄栅氧，并填冗余金属块保障 `CMP` 抛光平坦度；`LVS` 提取版图晶体管连通图核验与网表图同构；`LEC` 用布尔可满足性算法穷尽证明 `ECO` 修补与插扫描链后的终版网表等价于黄金 `RTL`；`ERC / IR / EM` 拦截悬空栅、闩锁效应、动态压降与电迁移断路。下线后为筛除随机尘埃坏片，`DFT` 将内部触发器换为 `SDFF` 串成移位寄存器扫描链，经移入、单拍捕获与移出配合 `ATPG` 检出固定型粘连故障，并借 `MBIST` 状态机执行 `March C-` 全速自检 `SRAM` 及电熔丝冗余行列替换。

关于 `300 mm` 晶圆 `DPW`、负二项式良率、拼车平衡点与芯粒经济学。芯片单价由掩膜等 `NRE` 按出货量均摊加单颗可变成本构成；小批量原型借 `MPW` 拼车分摊掩膜费，越过数千颗平衡点的量产改用专用全掩膜。晶圆按 $\text{DPW} \approx \lfloor \pi (d_{\text{eff}}/2)^2 / A - \pi d_{\text{eff}} / \sqrt{2A} \rfloor$ 估算切出数，按考虑缺陷聚类的负二项式模型 $Y_{\text{NB}} = (1 + D_0 A / \alpha)^{-\alpha}$ 核算良率。面积翻倍同时引发切出数减半与良率高次幂滑坡，令大芯片成本超线性陡增；将 `600 mm²` 单芯片拆为 `4` 颗 `162 mm²` 芯粒可将良率由 `57.87%` 提至 `85.40%`，计入封装费仍净省约 `27.8%`，奠定了第 3.6.6 节芯粒解耦动机。

关于等效门数、`SRAM` 面积主导、布局利用率及受限边界判定。跨工艺度量逻辑规模需除以同库 `NAND2_X1` 面积折算为等效门数 `kGE`，再除以 `65%` 至 `80%` 布局利用率预留缓冲与绕线空间。先进工艺 `6T SRAM` 位单元微缩显著放缓且含译码与灵敏放大外围，令片上缓存常占现代处理器与加速器核心面积的 `50%` 至 `70%`。裸片内边长取焊盘环周长 $\lceil N_{\text{pad}}/4 \rceil p_{\text{pad}}$ 与核心边长 $\sqrt{A_{\text{core}}}$ 较大者，分别对应内部留白的焊盘受限形态与核心受限形态。

关于芯片算力、面积效率、能效核算及同口径评估规范。单颗乘加器每拍计 `2` 次运算，峰值为 $P_{\text{peak}} = 2 \times N_{\text{MAC}} \times f_{\text{clk}}$，乘以实际利用率得有效吞吐，除以完整裸片面积得 $\text{TOPS/mm}^2$，除以全片总功耗得 $\text{TOPS/W}$（倒数即 $\text{pJ/op}$）。工程审计须剔除混报稀疏低位宽、分母裁剪仅算阵列及跨高低压频率角拼接水分，在同工艺、同全片面积与单一工作点下联合申报延迟与吞吐。

## 参考来源

- John L. Hennessy, David A. Patterson，《Computer Architecture, A Quantitative Approach》（第 6 版），Morgan Kaufmann 出版，2017 年（第 1 章建立晶圆 `DPW`、负二项式良率与芯片面积超线性成本经济学模型）。
- Neil H. E. Weste, David Money Harris，《CMOS VLSI Design, A Circuits and Systems Perspective》（第 4 版），Addison-Wesley 出版，2010 年（涵盖 `DRC / LVS / ERC`、天线效应与 `CMP` 填充、焊盘受限面积规划及可测试性设计）。
- Michael L. Bushnell, Vishwani D. Agrawal，《Essentials of Electronic Testing for Digital, Memory and Mixed-Signal VLSI Circuits》，Springer 出版，2000 年（固定型粘连故障、扫描链、`ATPG` 与 `MBIST` 权威专著）。
- Mark Horowitz，《Computing's Energy Problem (and what we can do about it)》，发表于国际固态电路会议（`ISSCC`），2014 年（算术运算、片上 `SRAM` 与片外 `DRAM` 物理能耗标尺奠基文献）。
- Vivienne Sze, Yu-Hsin Chen, Tien-Ju Yang, Joel S. Emer，《Efficient Processing of Deep Neural Networks》，Springer 出版，2020 年（智能加速器片上存储面积开销与同口径 `FoM` 评估专著）。
