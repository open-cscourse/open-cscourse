# 逻辑综合与物理设计

当一款 64 位处理器核通过数亿拍寄存器传输级（register-transfer level，简称 RTL，用寄存器状态转移与组合布尔函数描述同步数字电路的抽象层级）仿真测试时，宿主机内存中的电路依然只是一组零连线延迟的理想布尔方程。仿真器假定信号跨越模块边界只需零皮秒，假定时钟边沿在同一时刻抵达全片数十万颗触发器，也无需理会供电导线的电阻压降。一旦这组方程落入先进互补金属氧化物半导体（complementary metal-oxide-semiconductor，简称 CMOS，利用成对 P 型与 N 型场效应晶体管实现低静态功耗开关的硅基工艺）硅片，物理世界的电磁与几何约束便立刻显现：随着金属线宽微缩至数十纳米，细长铜导线的分布电阻电容（resistance-capacitance，简称 RC，导线寄生电阻与邻线耦合电容乘积决定的信号传播时间常数）延迟反超晶体管自身的开关门延迟，占据关键路径总耗时的六成以上；数千万晶体管在时钟沿同步翻转抽取数安培瞬态电流，令局部供电电压跌落并拖慢门翻转速度；相距数毫米的两颗触发器接收到同源时钟脉冲的时刻亦会错开上百皮秒。填平零延迟布尔方程与可制造几何版图即图形数据系统二型文件（graphic data system II，简称 GDSII，记录芯片各层多边形坐标的流片交付标准）之间的鸿沟，依靠电子设计自动化（electronic design automation，简称 EDA，自动完成集成电路编译、布局、布线与验证的算法工具链）后端两大闭环：逻辑综合（logic synthesis）将行为级 RTL 代码翻译化简并映射为标准单元门级网表，物理设计（physical design，又称布局布线 place and route）在二维核心区内规划供电网络、摆放标准单元、生长平衡时钟树并在十余层金属轨道上完成无冲突走线，在性能、功耗与面积（performance, power, and area，简称 PPA，对应最高主频、总能耗与硅片面积成本）三维空间内达成严格的时序收敛。

## 可综合硬件子集与逻辑综合三阶段映射

硬件描述语言（hardware description language，简称 HDL，如 SystemVerilog 与 Verilog）兼具电路结构建模与离散事件测试激励两套职责。数字仿真器运行在通用中央处理器（central processing unit，简称 CPU）上，可随时读写磁盘文件、按动态变量改变循环上界，或在事件队列中等待精确的 5 纳秒模拟时间；而逻辑综合器输出的网表必须全部转化为硅片上位置与晶体管数目固定的逻辑门与边沿触发器。缺乏确定硅片电路原语对应关系的纯仿真语法均无法物理落地，唯有具备明确门级映射语义的可综合 RTL 子集能够进入后端编译管线。下表归纳了五类典型纯仿真语法的物理阻碍及对应的可综合硬件编码范式。

| 语言结构类别 | 不可综合的纯仿真语法示例 | 无法映射为硅片原语的物理根源 | 对应的可综合 RTL 硬件编码范式 |
|---|---|---|---|
| 时间延迟控制 | `#5 a = b;` 绝对时间等待 | 门延迟随工艺、电压与温度（process, voltage, and temperature，简称 PVT）漂移，硅片无精确延时固定纳秒的数字原语 | 用同步时钟边沿驱动的计数器或状态机按确定时钟拍数延时 |
| 上电初态过程 | `initial begin q = 0; end` | 上电瞬间供电爬升存在随机热噪声竞争，无法单凭软件声明保证全片触发器初态 | 引入显式同步或异步复位引脚 `rst_n`，靠复位脉冲拉入确定初态 |
| 循环控制语句 | `for (i = 0; i < dyn_n; i++)` 动态上界 | 硬件循环对应电路在二维硅片上的空间复制展开，流片后门数无法随输入动态增减 | 仅用编译期常量上界循环做空间展开，动态迭代改写为跨拍状态机 |
| 过程敏感列表 | `always @(posedge clk or posedge clk2)` | 标准单边沿 D 触发器仅含一路时钟采样端，无法同时受两路独立时钟边沿驱动 | 严守单时钟单边沿加可选复位的 `always_ff @(posedge clk or negedge rst_n)` |
| 实数与系统调用 | `real` 浮点数与 `$fopen` 文件读写 | 连续实数与宿主机操作系统调用无对应标准单元硬件原语 | 按确定位宽显式构建定点或浮点算术通路，调试打印隔离在仿真宏内 |

前端功能冻结后，逻辑综合器（商业主流包括 Synopsys Design Compiler 与 Cadence Genus，开源代表为 Yosys）协同读取三份契约文件启动编译，如下图所示。除可综合 RTL 源码外，第二份是代工厂提供的 Liberty `.lib` 标准单元库，其中用非线性延迟模型（nonlinear delay model，简称 NLDM，以输入信号转换时间与输出负载电容为二维索引查表插值求取门延迟的模型）标定了单元面积、引脚电容与翻转能耗；第三份是界定优化边界的标准设计约束（Synopsys Design Constraints，简称 SDC，用 Tcl 脚本描述时钟频率、端口环境与时序豁免规则的标准文件）。

![逻辑综合三阶段流水线读取可综合 RTL、SDC 约束与 Liberty 单元库，依次完成通用网表翻译、与非倒相图公因式化简及标准单元工艺映射。](fig/synthesis_aig_mapping.svg){width=90%}

SDC 脚本为综合器确立物理靶心：`create_clock` 规定主时钟周期与占空比，`set_clock_uncertainty` 在时钟树生长前预留偏斜与抖动裕度，`set_input_delay` 与 `set_output_delay` 扣除芯片外部上下游模块已占用的周期预算以消除端口时序盲区，`set_driving_cell` 与 `set_load` 则限定输入端口外部驱动内阻与输出端口负载电容。此外，架构师须显式声明两类时序例外（timing exceptions）裁剪无效搜索空间：伪路径 `set_false_path` 豁免物理连通但无单拍同步采样要求的路径（如跨异步时钟域双触发器同步器首级输入，以及复位配置后保持恒定的静态控制寄存器）；多周期路径 `set_multicycle_path` 放宽协议上允许跨越 $N$ 拍（$N \ge 2$）才使能采样的慢速乘除通路。漏写时序例外会令综合器将豁免路径误判为单拍违例，盲目换上大面积且高漏电的低阈值电压（low threshold voltage，简称 LVT，开启快但亚阈值静态漏电高出数倍的晶体管档位）单元，挤占真正关键路径的资源。

在三份契约驱动下，逻辑综合器按上图的“翻译、优化、映射”三阶段流水线生成标准单元网表[^364-brayton-abc]。

[^364-brayton-abc]: 多级布尔逻辑化简、与非倒相图代数重写以及动态规划树覆盖工艺映射的算法体系，参见 Robert K. Brayton 等发表于《Proceedings of the IEEE》的《Multilevel Logic Synthesis》及加州大学伯克利分校 ABC 综合引擎技术文献。

第一阶段翻译与精细化（translation and elaboration）解析语法树并展开参数与定界循环，将算术比较运算及条件分支推断为抽象加法器、多路选择器（multiplexer，简称 MUX，按控制端电平从多路输入选通一路输出的开关单元）与边沿触发器。若组合逻辑 `always_comb` 块的条件分支遗漏信号赋值，硬件为维持原值便会推断出电平透明锁存器，易放任毛刺穿透并引入时序环路。该阶段输出与具体代工厂解耦的通用布尔技术网表（generic technology，简称 GTECH）。

第二阶段工艺无关逻辑优化（technology-independent optimization）将布尔控制网络转化为紧凑的与非倒相图（and-inverter graph，简称 AIG，内部节点全为二输入与门、有向边带圆点标记代表取反的有向无环图），依次执行常数传播、悬空死逻辑剪除、布尔代数重写与公共子表达式提取。如上图第二阶段所示，$F = (a \land b) \lor (a \land c)$ 经公因式提取化为 $F = a \land (b \lor c)$ 并借德摩根定律表示为带反相边的两级与节点，在不依赖工艺参数的前提下从源头削减布尔算子与连线。

第三阶段标准单元工艺映射（technology mapping）在多扇出节点处将 AIG 切分为扇出自由树，用动态规划树覆盖算法匹配 `.lib` 标准单元模板。例如面对“两路相与再同第三路相或取反”子树，分立与门、或门加反相器级联共需 14 颗晶体管且经历三级栅电容充放电，而映射器直接调用仅含 6 颗晶体管、单级上下拉互补网络一次导通的与或非复合门（and-or-invert，简称 AOI，如 `AOI21` 单元），令传播延迟与单元面积同步下降逾四成。与此同时，映射器依据每个输出端挂载的下游引脚总电容查询 `.lib` 二维 NLDM 表，自动选配 X1、X2 或 X4 驱动强度档位，并对同步复位或全局使能等上千扇出的控制信号自动插入分级缓冲树分摊电容负载，确保全网信号边沿斜率满足最大转换时间约束，最终导出门级 Verilog 网表（`.v`）。

## 数据通路微结构权衡与跨级寄存器重定时

当模块包含宽位宽算术通路或手工切分的流水级负载失衡时，局部布尔化简已难奏效，综合器须启用算术微结构帕累托寻优、跨组合逻辑寄存器重定时与门控时钟自动变换，如下图所示。

![数据通路加法器随周期约束在帕累托前沿切换微结构，跨组合逻辑寄存器重定时通过前移触发器将三级流水线最慢周期由 550 ps 压缩至 400 ps。](fig/datapath_retiming.svg){width=90%}

在算术数据通路综合中，同一句 64 位加法 `assign sum = a + b;` 会随 SDC 周期松紧被映射至面积与延迟帕累托前沿（Pareto frontier，不劣化至少一项指标便无法改善另一项指标的最优折中边界）上的不同硬件拓扑，如上图左栏所示。周期宽裕时，综合器选用 64 级全加器串联的行波进位加法器（ripple-carry adder，简称 RCA，进位逐比特串行向高位传递的结构），进位链须穿透全部 64 级逻辑门，面积与关键延迟均呈 $O(n)$ 线性开销，以最慢速度换取最小面积功耗；周期中等时切换至稀疏中间节点的 Brent-Kung 并行前缀超前进位树，通过分层合并群组进位生成与传播信号，以温和的面积增幅将 64 位加法的进位级数压缩至 $2\log_2 64 - 1 = 11$ 级；周期逼近工艺极限时则启用跨位密集互连的 Kogge-Stone 并行前缀树，付出 $O(n\log_2 n)$ 最大单元面积与横跨半个数据通路的 32 根并行长线电容代价，将 64 位进位深度压至 $\log_2 64 = 6$ 级理论下限。对连续乘累加运算，算术引擎可借华莱士树进位保留压缩器实施算术融合以省去中间进位传播；而在面积优先约束下，对互斥条件分支内的同类算子则可启用资源共享，以前级多路器分时复用同一物理算术阵列。

针对手工划分流水线常见的相邻级组合耗时失衡，综合器可调用 Charles Leiserson 与 James Saxe 提出的寄存器重定时（register retiming，在不改变外部输入输出拍数与功能等价性的前提下，将内部触发器跨过组合逻辑子块前移或后移以均衡各级路径延迟的图变换算法）[^364-retiming]。下面用动态规划函数 `retime_pipeline_stages` 求解固定流水级数下的最优触发器切分点。

[^364-retiming]: 跨组合逻辑顶点迁移触发器以最小化时钟周期或寄存器总数的多项式时间算法，参见 Charles E. Leiserson 与 James B. Saxe 于 1991 年发表于《Algorithmica》的论文《Retiming Synchronous Circuitry》。

```python
def retime_pipeline_stages(blocks_ps, init_cuts, t_cq_ps=50.0, t_setup_ps=50.0):
    """在保持流水线级数不变的前提下，跨组合子块重定时触发器切分点以最小化最慢级周期。"""
    num_stages, n_blk = len(init_cuts) + 1, len(blocks_ps)

    def stage_delays(cuts):
        pts = [0] + list(cuts) + [n_blk]
        return [sum(blocks_ps[pts[i]:pts[i + 1]]) for i in range(len(pts) - 1)]

    dp = {(0, 0): (0.0, ())}
    for k in range(1, num_stages + 1):
        for j in range(k, n_blk - (num_stages - k) + 1):
            best = None
            for i in range(k - 1, j):
                if (k - 1, i) not in dp:
                    continue
                cand_max = max(dp[(k - 1, i)][0], sum(blocks_ps[i:j]))
                cand_cuts = dp[(k - 1, i)][1] + ((j,) if k < num_stages else ())
                if best is None or cand_max < best[0]:
                    best = (cand_max, cand_cuts)
            dp[(k, j)] = best
    init_d = stage_delays(init_cuts)
    opt_max, opt_cuts = dp[(num_stages, n_blk)]
    return {"init_stages_ps": init_d, "opt_cuts": list(opt_cuts),
            "init_period_ps": round(max(init_d) + t_cq_ps + t_setup_ps, 2),
            "opt_stages_ps": stage_delays(opt_cuts),
            "opt_period_ps": round(opt_max + t_cq_ps + t_setup_ps, 2)}
```

考察上图右栏延迟依次为 140、160、150、90、80、110 与 110 ps 的 7 段串联组合子块，计入触发器 $t_{\text{cq}} = 50\ \text{ps}$ 与 $t_{\text{setup}} = 50\ \text{ps}$。在初始切分 `[3, 5]` 下，三级组合延迟分别为 450.0 ps、170.0 ps 与 220.0 ps，受首级瓶颈拖累，最小合法周期达 550.0 ps（1.82 GHz）。经重定时将两级触发器前移至 `[2, 4]` 后，首级尾部的 150 ps 子块与次级尾部的 80 ps 子块依次后移，三级组合延迟均衡为 300.0 ps、240.0 ps 与 300.0 ps，最小周期压缩至 400.0 ps（2.50 GHz），零额外周期开销收获 37.5% 主频跃升。

在动态功耗削减方面，时钟网络与触发器内部时钟缓冲每拍翻转两次，常耗散全片动态功耗的 30% 至 45%。对上升沿触发且带使能端的宽寄存器组 `if (en) q <= d;`，综合器自动摘除每比特数据端冗余的反馈多路器，改在公共时钟支路插入锁存型集成门控时钟（integrated clock gating，简称 ICG，内置负电平透明锁存器与二输入与门的专用无毛刺门控单元）：当时钟处于低电平时，内部锁存器透明放行前端组合使能信号完成建立；当时钟跳变为高电平时，锁存器立即闭锁冻结使能端，杜绝高电平期间使能毛刺混入与门切碎时钟脉冲产生窄脉冲亚稳态，并在空闲拍彻底关停整组 64 颗触发器与局部时钟翻转。此外，早期统计线负载模型（wireload model，简称 WLM）仅凭扇出数查表猜估连线 RC 而无二维坐标，在纳米互连主导下极易失准；现代流程已全面升级为读入粗略核心外框并内置快速布局估算曼哈顿线长的拓扑物理感知综合（physical-aware synthesis）。

## 布图规划、供电网格与两步标准单元布局

门级网表交付物理设计平台（商业主流为 Cadence Innovus 与 Synopsys IC Compiler II，开源代表为 OpenROAD）后，电路正式踏入受二维面积、欧姆定律与光刻规则支配的硅片空间。物理设计前半程先行完成布图规划（floorplanning）与电源分配网络（power delivery network，简称 PDN，将封装引脚直流电能低阻抗输送至片内各晶体管的多层金属供电网格）构建，如下图所示。

![布图规划将大型 SRAM 硬宏贴靠核心区边缘并加装禁布保护圈，多层正交电源分配网络经叠层通孔柱直联底层电源轨以抑制瞬态电压降。](fig/floorplan_pdn.svg){width=90%}

布图规划划定裸片尺寸、外围输入输出焊盘环以及中央核心逻辑区长宽比。核心区初始标准单元利用率通常控制在 60% 至 75%，为后续插入数万颗时钟缓冲器、驱动门放大与绕线预留空白站点。现代处理器片上系统（system on chip，简称 SoC）常集成多块定制版图的静态随机存取存储器（static random-access memory，简称 SRAM，六管高速缓存阵列硬核）与接口知识产权硬核（intellectual property，简称 IP）。因硬宏内部占用底层金属形成布线阻挡，摆放硬宏须严守三项准则：第一，全部硬宏成组贴靠核心区边缘与角落排布，将中央连续矩形腹地留给数百万标准单元自由互连，避免割裂走线通道；第二，旋转硬宏使其高密度数据地址引脚朝向核心区中央；第三，在硬宏四周划定数微米宽的禁布保护圈（halo，禁止摆放标准单元的净空带），防止普通逻辑门紧贴硬宏堵塞百余根引脚的出线通孔，并对硬宏间窄缝施加阻挡以防形成拥塞孤岛。

随后架设全片电源分配网络。供电路径存在寄生电阻 $R_{\text{PDN}}$ 与封装电感 $L_{\text{pkg}}$，数千万逻辑门在时钟沿同步翻转抽取瞬态大电流 $I(t)$ 时会引发瞬态电压降（IR drop）：

$$V_{\text{drop}}(t) = I(t)\cdot R_{\text{PDN}} + L_{\text{pkg}}\frac{\mathrm{d}I(t)}{\mathrm{d}t}$$

局部压降一旦超出标称供电电压 $V_{\text{DD}}$ 的 5% 至 10%，栅源过驱动电压缩水便会令门延迟延长并诱发建立违例。同时，依据布莱克（Black）经验寿命方程，金属导线的平均无故障寿命随温度升高呈指数衰减、随电流密度平方呈反比缩短；细金属线若长期承载过高单向电流密度，导电电子持续撞击金属晶格原子（电子风效应）令金属原子顺电子流迁移，上游拉出空洞断路、下游隆起晶须刺穿介质短路，称为电迁移（electromigration，简称 EM）老化失效。为此，PDN 利用顶层超厚低阻金属铺设纵横正交的 $V_{\text{DD}} / V_{\text{SS}}$ 供电条带，在交叉点经叠层通孔柱阵逐层垂直铆接至底层 M1 标准单元行水平电源地轨（相邻两行标准单元通常采取奇偶行上下镜像翻转排布，从而背靠背共享同一条加宽的公共 $V_{\text{DD}}$ 或 $V_{\text{SS}}$ 水平导轨以节省行间距并降低轨线电阻），辅以空白站点填充高栅容去耦电容单元就近吸收高频 $\mathrm{d}I/\mathrm{d}t$ 尖峰。

供电网落定后，标准单元自动布局（placement）为数百万逻辑门求解精确坐标 $(x_i, y_i)$，现代求解器（如 RePlAce）普遍采用“连续全局解析摊开、离散合法化与局部交换”的两步架构[^364-kahng-pd]，如下图所示。

[^364-kahng-pd]: 超大规模集成电路布图规划、半周长线长解析全局布局、合法化详细布局、时钟树综合与两步自动布线的算法体系，参见 Andrew B. Kahng、Jens Lienig、Igor L. Markov 与 Jin Hu 合著《VLSI Physical Design: From Graph Partitioning to Timing Closure》（第 2 版），Springer 出版。

![标准单元两步布局先经平滑半周长线长加密度势能项全局均匀摊开，再经合法化对齐行站点并通过成对交换将总半周长线长降至 17.6 um。](fig/placement_hpwl.svg){width=90%}

第一步全局布局（global placement）暂且松弛离散不重叠网格约束，极小化网表超图所有多引脚超边 $e \in E$ 外接矩形的半周长线长（half-perimeter wirelength，简称 HPWL，包围同网全部引脚最小外接矩形的宽高之和）：

$$\text{HPWL}(x, y) = \sum_{e \in E} \left[ \left(\max_{u \in e} x_u - \min_{u \in e} x_u\right) + \left(\max_{u \in e} y_u - \min_{u \in e} y_u\right) \right]$$

对二引脚与三引脚网线，HPWL 精确等于直角曼哈顿斯坦纳最小树线长。为防止单纯极小化线长导致所有单元坍缩重叠至同一点，解析布局器用对数指数和光滑函数 $\widetilde{\text{HPWL}}(x, y)$ 逼近线长，并把单元面积类比为正电荷建立二维静电场排斥密度惩罚项 $D(x, y)$，用加速梯度法迭代求解 $\min_{x, y}\big[\widetilde{\text{HPWL}}(x, y) + \lambda D(x, y)\big]$，随权重 $\lambda$ 递增把团聚单元均匀推展至全核心区并拉近强耦合簇。第二步合法化与详细布局（legalization and detailed placement）将连续坐标就近对齐至等高标准单元行与整数站点消除重叠，再通过相邻站点成对交换进一步缩减线长，如下面函数 `compute_total_hpwl` 与 `refine_placement_swaps` 所示。

```python
def compute_total_hpwl(coords, nets):
    """计算多引脚超图网表的总半周长线长（Half-Perimeter Wirelength，单位 um）。"""
    total = 0.0
    for net in nets:
        xs = [coords[cell][0] for cell in net]
        ys = [coords[cell][1] for cell in net]
        total += (max(xs) - min(xs)) + (max(ys) - min(ys))
    return round(total, 2)


def refine_placement_swaps(coords, nets):
    """在合法化标准单元站点上执行成对单元坐标交换的详细布局局部线长优化。"""
    cur, cells = dict(coords), sorted(coords.keys())
    cur_hpwl, swaps, improved = compute_total_hpwl(cur, nets), 0, True
    while improved:
        improved = False
        for i in range(len(cells)):
            for j in range(i + 1, len(cells)):
                c1, c2 = cells[i], cells[j]
                cur[c1], cur[c2] = cur[c2], cur[c1]
                cand_hpwl = compute_total_hpwl(cur, nets)
                if cand_hpwl < cur_hpwl - 1e-9:
                    cur_hpwl, swaps, improved = cand_hpwl, swaps + 1, True
                else:
                    cur[c1], cur[c2] = cur[c2], cur[c1]
    return {"coords": cur, "hpwl_um": cur_hpwl, "swaps": swaps}
```

分布在上下两行六个合法站点上的单元 `C0` 至 `C5` 由四条超边互连，初始交错坐标总 HPWL 为 27.2 um；经 3 次成对站点交换聚拢耦合簇后，总 HPWL 降至 17.6 um，连线总长与寄生电容同步缩减 35.3%。

## 时钟树综合、片上工艺变异与多层自动布线

标准单元落定坐标后，必须优先处理扇出达数十万至数百万颗触发器的全局同步时钟网。若按普通信号网直连布线，庞大扇出电容与长线电阻将令时钟边沿严重退化，并使近端与远端触发器产生数百皮秒到达时差。故须在真实布局坐标上执行时钟树综合（clock tree synthesis，简称 CTS，构建几何对称或 RC 负载平衡的多级时钟缓冲树以对齐全片叶节点触发器时钟到达时刻的步骤），如下图所示。

![对称 H 树时钟树综合对齐全片叶节点触发器插入延迟，受控正偏斜可为关键长路径借出周期预算，片上工艺变异则对发射与捕获路径施加早晚降额。](fig/cts_skew_ocv.svg){width=90%}

顶层主干时钟常采用分形对称的 H 树结构，每次水平与垂直分叉均保持几何等长与对称负载，底层局部簇结合上升下降延迟相等的专用时钟缓冲器对齐各触发器的插入延迟。设捕获触发器与发射触发器的时钟到达时刻分别为 $t_{\text{clk,cap}}$ 与 $t_{\text{clk,launch}}$，两者空间路径差定义为时钟偏斜（clock skew）$\delta_{\text{skew}} = t_{\text{clk,cap}} - t_{\text{clk,launch}}$；锁相环噪声与电源纹波引发的周期边沿随机晃动称为时钟抖动（clock jitter），直接从有效周期扣除。代入时钟偏斜后，同步路径须同时满足建立时间与保持时间不等式：

$$T_{\text{clk}} + \delta_{\text{skew}} \ge t_{\text{cq}} + t_{\text{comb,max}} + t_{\text{setup}}$$

$$t_{\text{cq}} + t_{\text{comb,min}} \ge t_{\text{hold}} + \delta_{\text{skew}}$$

对照两式可见 $\delta_{\text{skew}}$ 的双向耦合效应：在捕获时钟支路人为引入受控正偏斜（$\delta_{\text{skew}} > 0$，捕获时钟晚到）可拓宽建立不等式左端有效周期，向后级较宽裕的流水级借用时间预算挽救当前长路径建立违例，称为有用偏斜（useful skew）；但同一正偏斜会原封不动抬高保持不等式右端门槛，极易在短路径上诱发保持违例。此外，纳米制程下同一裸片内部不同空间位置的晶体管阈值与金属厚度仍存在微观随机漂移，即片上工艺变异（on-chip variation，简称 OCV）。签核时须对发射与捕获路径非对称乘上早晚降额系数（如慢路径乘 1.05、快路径乘 0.95），在共享主干段扣除重复计入的共同路径悲观度，并在 14 nm 以下先进节点进一步引入随逻辑级数 $N$ 按 $1/\sqrt{N}$ 统计抵消随机涨落的参数化片上变异（parametric OCV，简称 POCV）模型，避免过度悲观降额浪费面积与功耗。

时钟网优先锁定走线后，自动布线器分全局布线与详细布线两阶段在十余层金属叠层中连通数千万根信号网，如下图所示。

![全局布线统计粗网格边界容量并通过拆线重布绕开拥塞热点区，详细布线在多层奇偶正交金属轨道上精确打孔并借跳层消解等离子刻蚀天线效应。](fig/routing_layers.svg){width=90%}

第一阶段全局布线（global routing）将各金属层划分为粗粒度布线网格单元（grid cell，简称 GCell），统计每条边界的可用轨道容量与斯坦纳树走线需求以生成二维拥塞热力图；一旦出现需求超出容量的红色热点，便通过拆线重布引导非关键网线沿周边低拥塞走廊绕行直至溢出归零。第二阶段详细布线（detailed routing）在 GCell 走廊内精确分配金属轨道与跨层通孔：底层细间距金属（M1 至 M3）用于单元内部短互连，中层金属（M4 至 M7）采用偶数层水平、奇数层垂直的正交优先走线承担跨块信号传输，顶层超厚低阻金属（M8 及以上）专供电源网格与主干时钟。详细布线器须清零最小线距、最小面积与通孔包边等上千条设计规则检查（design rule checking，简称 DRC，核验版图几何尺寸间距是否符合光刻制造极限的规则集）违例，同时消解等离子干法刻蚀期间长悬空金属线搜集静电荷击穿底层薄栅氧的天线效应（antenna effect），在栅极附近自动跳上高层短金属线截断蚀刻面积或就近接入反偏泄放二极管。

## 静态时序签核、违例修复与开源后端工具链

布线完成后，寄生提取引擎提取三维导线分布电阻与耦合电容并输出标准寄生交换格式（standard parasitic exchange format，简称 SPEF，记录网线分段寄生 RC 网络的标准文件），交由签核静态时序分析（static timing analysis，简称 STA，商业标杆为 PrimeTime，开源为 OpenSTA）在多工艺角下终审。STA 将相邻寄存器间的组合网表建模为有向无环图（directed acyclic graph，简称 DAG），免输入测试激励，经一次拓扑正向扫描求各节点最晚到达时间（arrival time），再经逆拓扑反向扫描求满足周期截止约束的最晚要求时间（required time），相减即得节点松弛裕量（slack），如下面函数 `analyze_dag_sta` 所示。

```python
def analyze_dag_sta(nodes, edges, clk_period_ps, t_cq_ps=50.0, t_setup_ps=40.0):
    """在组合逻辑有向无环图上正反向传播到达时间与要求时间，核算端点裕量、WNS 与 TNS。"""
    succ = {u: [] for u in nodes}
    pred = {u: [] for u in nodes}
    for u, v in edges:
        succ[u].append(v)
        pred[v].append(u)
    in_deg = {u: len(pred[u]) for u in nodes}
    queue, topo = [u for u, d in in_deg.items() if d == 0], []
    while queue:
        u = queue.pop(0)
        topo.append(u)
        for v in succ[u]:
            in_deg[v] -= 1
            if in_deg[v] == 0:
                queue.append(v)
    arrival, required = {}, {}
    for u in topo:
        arrival[u] = (t_cq_ps if not pred[u] else max(arrival[p] for p in pred[u])) + nodes[u]
    for u in reversed(topo):
        required[u] = (clk_period_ps - t_setup_ps) if not succ[u] else min(
            required[s] - nodes[s] for s in succ[u])
    slack = {u: round(required[u] - arrival[u], 2) for u in nodes}
    ep_slacks = {u: slack[u] for u in topo if not succ[u]}
    wns = min([0.0] + list(ep_slacks.values()))
    tns = sum(s for s in ep_slacks.values() if s < 0.0)
    return {"arrival": arrival, "required": required, "slack": slack,
            "endpoint_slacks": ep_slacks, "wns_ps": round(wns, 2), "tns_ps": round(tns, 2)}
```

审视时序报告须联立两项核心指标，如下图所示：最差负裕量（worst negative slack，简称 WNS）取最慢违例端点的负裕量标定主频缺口，总负裕量（total negative slack，简称 TNS）累加全部违例端点的负值（正裕量不抵消）刻画违例广度。在 500.0 ps 目标周期（$t_{\text{cq}} = 50.0\ \text{ps}$，$t_{\text{setup}} = 40.0\ \text{ps}$，截止时刻 460.0 ps）下，含中间门 `G1`（120.0 ps）、`G2`（160.0 ps）、`G3`（180.0 ps）的三端点网表中，`OUT1`（140.0 ps）经 `G2 -> G3 -> OUT1` 最晚到达 530.0 ps（裕量 -70.0 ps），`OUT2`（280.0 ps）到达 490.0 ps（裕量 -30.0 ps），`OUT3`（60.0 ps）到达 230.0 ps（裕量 +230.0 ps），故 WNS 为 -70.0 ps、TNS 为 -100.0 ps。小 TNS 可靠局部调优快速清零，数万皮秒的巨额 TNS 则暴露流水级过浅或严重拥塞，须退回修改架构或布图。

![静态时序分析在有向无环图上正反向传播求取端点裕量，向保持违例短路径插入延迟缓冲器实现双端收敛，并贯通全开源后端流片栈。](fig/sta_closure_openeda.svg){width=90%}

残余违例的局部工程变更修复须在多工艺角多工作模式（同时覆盖正常功能模式与可测性扫描移位模式，以及慢速高温、慢速低温温度反转与快速低温等极端 PVT 角）下严守“先修建立、后修保持”次序：慢角建立违例优先靠原位换用同轮廓 LVT 快速单元、放大前级驱动档位，或沿长导线等间距插入中继缓冲器（由于长度为 $L$ 的金属导线总电阻与总电容均同 $L$ 成正比，无缓冲直连的埃尔莫尔 RC 传播延迟随 $L^2$ 二次方剧增，等距分段插入中继器可将连线延迟还原为随距离线性增长）来化解；快角保持违例因保持不等式不含周期 $T_{\text{clk}}$、流片后降频丝毫无救，必须在短路径分支串联插入小尺寸延迟缓冲器垫高 $t_{\text{comb,min}}$，同时核验其慢角最大附加延迟不破坏建立裕量，如下面函数 `close_timing_with_hold_buffers` 所示。

```python
def close_timing_with_hold_buffers(paths, clk_period_ps, buf_min_ps=22.0, buf_max_ps=38.0):
    """核验考虑时钟偏斜的建立与保持裕量，并在短路径插入延迟缓冲器实现双端时序收敛。"""
    results = []
    for p in paths:
        skew = p["skew_ps"]
        setup_pre = (clk_period_ps + skew) - (p["t_cq"] + p["t_comb_max"] + p["t_setup"])
        hold_pre = (p["t_cq"] + p["t_comb_min"]) - (p["t_hold"] + skew)
        n_buf = 0 if hold_pre >= 0.0 else math.ceil((-hold_pre) / buf_min_ps)
        setup_post, hold_post = setup_pre - n_buf * buf_max_ps, hold_pre + n_buf * buf_min_ps
        results.append({
            "name": p["name"], "n_buf": n_buf,
            "setup_pre_ps": round(setup_pre, 2), "hold_pre_ps": round(hold_pre, 2),
            "setup_post_ps": round(setup_post, 2), "hold_post_ps": round(hold_post, 2),
            "closed": setup_post >= 0.0 and hold_post >= 0.0,
        })
    return results
```

在 500.0 ps 周期下，长路径 `P_crit`（最大组合延迟 430.0 ps）借 +30.0 ps 有用正偏斜令建立裕量转正为 +10.0 ps；短路径 `P_short1`（偏斜 +20.0 ps）与 `P_short2`（偏斜 +45.0 ps）受正偏斜冲击产生 -5.0 ps 与 -38.0 ps 保持违例，自动插入 1 颗与 2 颗延迟缓冲器（快角 22.0 ps、慢角 38.0 ps）后，保持裕量恢复至 +17.0 ps 与 +6.0 ps，慢角建立裕量仍留有 +322.0 ps 与 +344.0 ps，双端圆满签核。

近年来，开源社区打破商业软件与保密工艺设计套件（process design kit，简称 PDK，包含器件模型、标准单元库与设计规则的晶圆厂工艺数据包）壁垒，建成了上图右栏所示的全开源 RTL-to-GDSII 实现栈[^364-openroad]：前端用 Chisel 等敏捷硬件构造语言参数化生成 Verilog，支撑起 PicoRV32、Ibex、CVA6 至高性能乱序核“香山”等 RISC-V 开源芯片；综合阶段由 Yosys 联动伯克利 ABC 完成 AIG 化简与标准单元映射；物理实现阶段由 OpenROAD 在统一内存数据库上全自动贯通布图供电、RePlAce 解析布局、TritonCTS 时钟树、TritonRoute 详细布线、OpenRCX 寄生提取与 OpenSTA 时序签核；配合公开库文件与光刻规则的 SkyWater 130 nm（sky130）及 IHP 130 nm（sg13g2）开源可制造 PDK，研发与教学团队得以在普通计算机上跑通从 RTL 直达 GDSII 的完整流片设计。当全部时序违例清零的 GDSII 版图导出后，芯片在送交晶圆厂制版光刻前还须通过全片几何与电路一致性物理验证，并在晶圆制造归来后接受硅后机台测试，这正是下一小节物理验证、流片与测试的核心议题。

[^364-openroad]: 开源综合套件 Yosys 与全自动物理实现平台 OpenROAD 的架构与流片实践，参见 Clifford Wolf《Yosys Open SYnthesis Suite》手册及 Tutu Ajayi 等发表于 DAC 2019 的论文《Toward an Open-Source Digital Flow: First Learnings from the OpenROAD Project》。

## 参考来源

| 文献或手册名称 | 作者或发布机构 | 核心涵盖内容 |
|---|---|---|
| 《VLSI Physical Design: From Graph Partitioning to Timing Closure》（第 2 版，Springer，2022） | Andrew B. Kahng, Jens Lienig, Igor L. Markov, Jin Hu | 布图规划、半周长线长解析全局布局、合法化详细布局、平衡时钟树综合、两阶段自动布线与寄生时序收敛完整算法体系 |
| 《CMOS VLSI Design: A Circuits and Systems Perspective》（第 4 版，Addison-Wesley，2010） | Neil H. E. Weste, David Money Harris | 行波进位与并行前缀超前进位加法器面积延迟帕累托拓扑、电源分配网络瞬态电压降与电迁移机理及数字后端设计方法学 |
| 《Synthesis and Optimization of Digital Circuits》（McGraw-Hill，1994）与《Multilevel Logic Synthesis》（Proceedings of the IEEE，1990） | Giovanni De Micheli; Robert K. Brayton 等 | 多级布尔代数逻辑化简、与非倒相图公因式提取重写以及动态规划树覆盖标准单元工艺映射奠基理论 |
| 《Retiming Synchronous Circuitry》（Algorithmica，1991） | Charles E. Leiserson, James B. Saxe | 跨有向图组合逻辑节点迁移同步触发器以均衡流水级关键路径并最小化时钟周期的寄存器重定时算法 |
| 《Yosys Open SYnthesis Suite》手册与《Toward an Open-Source Digital Flow: First Learnings from the OpenROAD Project》（DAC，2019） | Clifford Wolf; Tutu Ajayi 等（OpenROAD 项目组） | 开源逻辑综合器 Yosys、全自动物理设计平台 OpenROAD 架构以及配合 SkyWater sky130 与 IHP sg13g2 开源 PDK 的 RTL-to-GDSII 流片流程 |
