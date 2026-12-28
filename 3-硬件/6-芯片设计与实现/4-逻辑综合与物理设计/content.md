# 逻辑综合与物理设计

在第 3.6.1 节至第 3.6.3 节中，我们依次建立了晶圆代工厂工艺设计套件（PDK）、等高共轨标准单元库、非线性延迟模型（NLDM）与多工艺角（PVT）签核的物理契约，并掌握了寄存器传输级（RTL）编码规范、数字仿真引擎以及覆盖率驱动的功能验证与现场可编程门阵列（FPGA）原型方法。当前端团队清零逻辑缺陷并冻结设计规约后，芯片工程的核心追问随之转向物理落地，即数十万行抽象的 RTL 代码究竟经历怎样的自动化算法变换，方能映射为数千万颗标准单元，并在数十平方毫米核心区内完成无重叠摆放、低压降供电、等延迟时钟树分配与十余层金属线无冲突走线，最终在千兆赫兹时钟周期下同时满足建立与保持时间约束？系统拆解这一从抽象逻辑通往可制造版图的电子设计自动化（EDA）后端主干流程，正是本小节的核心任务。

为确保跨阶段分析的严谨性，此处预先确立三点口径。第一，数字芯片后端实现（back-end implementation）由“逻辑综合”（logic synthesis，将行为级 RTL 映射为门级标准单元网表）与“物理设计”（physical design，亦称布局布线 Place and Route，赋予网表二维空间坐标与三维金属互连几何）两大闭环构成；第二，所有后端决策均在性能（Performance，最高时钟频率）、功耗（Power，动态翻转功耗与静态漏电）与面积（Area，单元占地与布线膨胀）构成的 PPA 三维空间中权衡；第三，配套代码 `code/synth_phys_design.py` 为剥离商业求解器工程启发式细节的教学示意模型，用纯 Python 精确复现了有向无环图静态时序分析、跨组合逻辑寄存器重定时、半周长线长局部交换优化以及含时钟偏斜的保持时间缓冲器收敛算法。全节按四步脉络递进推演，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。围绕功能冻结的可综合 RTL 如何跨越纳米互连寄生与光刻规则落定为时序收敛物理版图这一核心问题，依次剖析可综合 RTL 子集与三阶段综合流水线、算术微结构变换与寄存器重定时及早期 PPA 评估、布图规划与正交供电网及标准单元两步布局，以及平衡时钟树综合、两阶段自动布线、静态时序签核与开源 EDA 生态。](fig/roadmap.svg){width=94%}

第一部分将划定可综合 RTL 硬件子集与纯仿真语法的物理分界线，阐明标准设计约束（SDC）与 Liberty `.lib` 工艺库如何界定综合搜索空间，并拆解通用布尔网表（GTECH）翻译、与非图（AIG）代数化简到动态规划标准单元映射的三阶段流水线。

第二部分将剖析综合级微结构变换，对比行波进位与并行前缀超前进位加法器树的面积延迟帕累托前沿，推演跨组合逻辑移动触发器的寄存器重定时（Retiming）与集成门控时钟（ICG）自动插入，解读最差负裕量（WNS）与总负裕量（TNS）报告并揭示传统线负载模型的空间失准根源。

第三部分将聚焦物理设计前半程，阐述布图规划（Floorplanning）中大型静态随机存取存储器（SRAM）硬宏贴边摆放与禁布保护圈（Halo）准则，剖析多层金属正交电源分配网络（PDN）抑制电压降（IR Drop）与电迁移（EM）的机理，并推导全局解析布局最小化半周长线长（HPWL）与合法化详细布局的两步求解流程。

第四部分将贯通物理设计后半程与开源生态，阐明高扇出同步时钟必须经时钟树综合（CTS）平衡偏斜的原因，梳理全局与详细布线、三维寄生（SPEF）提取与建立保持双端静态时序分析（STA）的缓冲器收敛闭环，最后介绍 `Yosys + OpenROAD` 配合开源 `130 nm` PDK 的全开源 RTL-to-GDSII 工具链与开源硬件流片实践。

读完本小节，读者应当能够辨析不可综合仿真语法的物理原因，复述逻辑综合三阶段变换及 SDC 伪路径与多周期约束的作用；能够定量分析加法器树帕累托权衡、寄存器重定时收益以及 WNS 与 TNS 的工程含义；能够说明硬宏贴边加 Halo 保护圈、正交供电网防压降电迁移及两步布局优化 HPWL 的原理；能够运用含时钟偏斜的建立与保持不等式设计缓冲器修复方案，并概述 `Yosys + OpenROAD` 开源后端流程的分工（正文末尾附有简明参考解答，供学完对照自检）。

## 可综合 RTL 子集与逻辑综合三阶段流程

硬件描述语言（HDL）兼具“电路结构建模”与“离散事件测试激励”双重职责。仿真器运行在宿主机中央处理器（CPU）上，能够维护模拟时间队列、读写磁盘文件或按运行时变量控制循环次数；而逻辑综合器的输出产物必须全部由硅片上真实存在的互补金属氧化物半导体（CMOS）逻辑门与边沿触发器在空间上固定互连而成。唯有具备明确硬件原语映射语义的“可综合 RTL 子集”（synthesizable RTL subset）方能进入后端实现流程。下表对比了典型不可综合仿真语法与可综合硬件编码范式的物理分界。

| 语言结构类别 | 不可综合的纯仿真语法示例 | 不可落地的底层物理根源 | 对应的可综合 RTL 硬件范式 |
|---|---|---|---|
| 时间延迟控制 | `#5 a = b;` 绝对时间等待 | 组合门延迟随工艺、电压与温度漂移，硅片无精确等待固定纳秒的数字原语 | 用同步时钟边沿触发的计数器或状态机按确定时钟拍数延时 |
| 初始化过程块 | `initial begin q = 0; end` | 上电瞬间电源爬升存在随机竞争，无法单凭一次声明保证全片触发器初态 | 引入显式同步或异步复位引脚（`rst_n`），靠复位脉冲拉入确定初态 |
| 循环控制语句 | `for (i = 0; i < dyn_n; i++)` 动态上界 | 硬件循环本质为电路在二维面积上的空间展开，流片后门数无法随输入动态增减 | 编译期常量上界循环执行空间展开，或拆为跨多拍迭代的时序状态机 |
| 过程敏感列表 | `always @(posedge clk or posedge clk2)` | 标准单边沿 D 触发器仅含单个时钟输入端，无法同时响应两路独立时钟跳变沿 | 遵循单时钟单边沿 `always_ff @(posedge clk or negedge rst_n)` 规范 |
| 实数与系统任务 | `real` 浮点数、`$fopen`、`$display` | 连续实数与宿主机操作系统调用无对应标准单元原语 | 按确定位宽显式设计定点或浮点算术通路，调试任务包裹于仿真宏内 |

锁定功能冻结的可综合 RTL 后，逻辑综合器（商业主流为 Synopsys Design Compiler 与 Cadence Genus，开源代表为 Yosys）协同读取三份契约文件启动编译，如下图所示。除 RTL 源文件与提供单元面积、引脚电容、二维 NLDM 时序表及功耗数据的 Liberty `.lib` 库（第 3.6.1 节）外，第三份核心契约是界定优化目标的“标准设计约束”（Synopsys Design Constraints，简称 SDC）脚本。

![可综合 RTL 子集边界、综合三大输入契约与逻辑综合三阶段变换流水线图。左栏对比不可综合仿真语法与可综合硬件子集，展示可综合 RTL、SDC 设计约束与 Liberty .lib 工艺库三大输入契约及时序例外的裁剪作用；右栏展示从翻译生成工艺无关 GTECH 网表、基于与非图 AIG 的布尔代数化简到动态规划标准单元工艺映射的三阶段流水线。](fig/synthesis_pipeline.svg){width=94%}

SDC 以 Tcl 语法刻画芯片外部时序环境，`create_clock` 设定主时钟周期与占空比，`set_clock_uncertainty` 预留时钟树生成前的偏斜与抖动裕度，`set_input_delay` 与 `set_output_delay` 扣除外部邻接模块已占用的周期预算以消除端口时序盲区，`set_driving_cell` 与 `set_load` 则规定输入端口外部驱动内阻及输出端口挂载的外部引脚电容负载。此外，架构师必须精准声明两类“时序例外”（timing exceptions）以裁剪无效优化空间。其一是伪路径 `set_false_path`，用于豁免物理连通但功能上绝无单拍有效采样要求的路径（如跨异步时钟域双触发器同步器首级输入，以及上电配置后保持恒定的静态控制寄存器）；其二是多周期路径 `set_multicycle_path`，用于放宽协议上允许跨越 $N$ 拍（$N \ge 2$）才使能采样的慢速多拍算术通路。遗漏时序例外会令综合器将上述路径误判为单周期违例，盲目堆砌高驱动大单元与高漏电低阈值（`LVT`）单元并挤占真正关键路径的资源。

在三大契约驱动下，逻辑综合器按前图右栏所示的“翻译、优化、映射”三阶段流水线生成门级网表[^brayton-abc]。

[^brayton-abc]: 多级布尔逻辑优化、与非图（AIG）代数重写以及有向无环图动态规划工艺映射的算法体系，参见 Robert K. Brayton 等发表于《Proceedings of the IEEE》的《Multilevel Logic Synthesis》及加州大学伯克利分校 ABC 综合引擎技术文献。

第一阶段“翻译与精细化”（Translation and Elaboration）解析 RTL 语法树，展开参数化模块与定界循环，将算术比较运算与 `case` / `if-else` 控制流推断为抽象加法器、多路选择器（MUX）及边沿触发器（若组合逻辑块遗漏条件分支赋值，则会被迫推断出易生毛刺与时序环路的电平锁存器），最终输出与具体晶圆厂无关的通用布尔网表（Generic Technology，简称 GTECH）。

第二阶段“与工艺无关的逻辑优化”（Logic Optimization）将布尔控制网络转化为紧凑的“与非图”（And-Inverter Graph，简称 AIG，内部节点全为二输入与门、边带反相标记），依次执行常数传播（折叠固定常量输入）、悬空死逻辑消除、布尔代数多级重写及公共子表达式提取（Common Subexpression Elimination）。例如将 $F = (a \land b) \lor (a \land c)$ 提取公因式化为 $F = a \land (b \lor c)$，在不依赖任何工艺参数的前提下从源头削减布尔算子数量。

第三阶段“工艺映射”（Technology Mapping）将 AIG 有向无环图在多扇出节点处切分为扇出自由树，用动态规划树覆盖算法匹配 `.lib` 标准单元模板。例如面对“两路相与再与第三路相或取反”子树，映射器直接调用仅含 `6` 颗晶体管、单级反相导通的复合门 `AOI21`（And-Or-Invert）替代独立的与门、或门加反相器级联，并依据下游扇出电容选配 `X1`/`X2`/`X4` 驱动档位以消除最大转换时间（`max_transition`）违例，最终导出门级 Verilog 网表（`.v`）。

## 综合级微结构变换与早期 PPA 评估

当关键路径距目标周期差距较大时，局部布尔化简已难奏效，综合器必须动用更高阶的数据通路微结构选择、跨级寄存器重定时与门控时钟变换，如下图所示。

![算术数据通路微结构帕累托前沿、集成门控时钟插入、跨组合逻辑寄存器重定时与 WNS/TNS 评估图。左栏展示同一行加法运算随周期约束在行波进位 RCA、Brent-Kung 树与 Kogge-Stone 前缀树之间的帕累托自动切换，以及锁存型门控时钟 ICG 降功耗原理与传统线负载模型 WLM 的空间失准；右栏展示三级流水线经寄存器重定时将最小周期从 550 ps 压缩至 400 ps 的过程及 WNS 与 TNS 的差异。](fig/datapath_and_retiming.svg){width=94%}

在算术数据通路综合中，同一句 `64` 位行为级加法 `assign sum = a + b;` 会随 SDC 时钟周期松紧被映射至面积与延迟“帕累托前沿”（Pareto Frontier，即不劣化一项指标便无法改善另一项指标的最优折中前沿）上的不同硬件拓扑。周期宽松时，综合器选用首尾串联全加器的“行波进位加法器”（Ripple-Carry Adder，简称 RCA），单元面积呈最小线性开销 $O(n)$，但进位串行穿透令关键延迟亦为 $O(n)$；周期中等时切换为稀疏中间节点的 `Brent-Kung` 并行前缀超前进位树，以温和面积换取 $2\log_2 n - 1$ 级对数延迟；周期极度苛刻时则启用密集跨位互连的 `Kogge-Stone` 前缀树，以 $O(n\log_2 n)$ 的最大面积与布线电容代价将进位级数压至 $\log_2 n$ 下限。此外，对互斥条件分支内的同类算术算子，综合器可在面积优先模式下实施“资源共享”（Resource Sharing），以前级多路器复用同一物理算术单元。

针对手工划分流水线常见的相邻级组合负载失衡，综合器可实施 Charles Leiserson 与 James Saxe 提出的“寄存器重定时”（Register Retiming）[^retiming]。在不改变外部输入输出周期拍数与功能等价性的前提下，重定时算法将内部流水线触发器跨过组合逻辑子块前移或后移，把瓶颈长级尾部的组合逻辑匀给相邻短级。配套代码 `code/synth_phys_design.py` 中的 `retime_pipeline_stages` 用动态规划求解了固定总级数下的最优触发器切分位置。

[^retiming]: 跨组合逻辑节点迁移触发器以最小化时钟周期或寄存器总数的图论算法，参见 Charles E. Leiserson 与 James B. Saxe 于 1991 年发表于《Algorithmica》的论文《Retiming Synchronous Circuitry》。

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

如前图右栏与 `code/test.py` 所示，`7` 个组合子块 `[140, 160, 150, 90, 80, 110, 110] ps` 在初始切分 `[3, 5]` 下三级延迟为 `450.0 ps`、`170.0 ps` 与 `220.0 ps`，计入 $t_{\text{cq}} = 50\ \text{ps}$ 与 $t_{\text{setup}} = 50\ \text{ps}$ 后最小周期受首级拖累达 `550.0 ps`（`1.82 GHz`）。经重定时将两级触发器前移至 `[2, 4]` 后，三级延迟均衡为 `300.0 ps`、`240.0 ps` 与 `300.0 ps`，最小周期骤降至 `400.0 ps`（`2.50 GHz`），零额外拍数代价收获 `37.5%` 主频跃升。

在动态功耗优化方面，时钟树与寄存器内部时钟缓冲常消耗全片动态功耗的 `30%` 至 `45%`。对带使能端的宽寄存器 `if (en) q <= d;`，综合器自动摘除每比特数据端冗余的反馈多路器，改在公共时钟支路插入标准单元库专用的锁存型无毛刺“集成门控时钟”（Integrated Clock Gating，简称 ICG，内置负电平透明锁存器冻结使能毛刺后再与时钟相与），在 `en = 0` 空闲拍彻底截断局部时钟与寄存器组的无效翻转并节省多路器面积。

完成映射后，综合器在组合逻辑有向无环图（DAG）上运行静态时序分析输出早期 PPA 报告。引擎免输入激励向量，经一次拓扑正向传播求各节点最晚到达时间（Arrival Time），再经逆拓扑反向传播求满足周期约束的最晚要求时间（Required Time），相减即得节点时序裕量（Slack）。配套代码 `code/synth_phys_design.py` 中的 `analyze_dag_sta` 实现了该正反向传播及核心汇总指标。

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

评估时序健康度须联立审视两项指标。第一项“最差负裕量”（Worst Negative Slack，简称 WNS）取最慢违例端点的负裕量，标定主频缺口；第二项“总负裕量”（Total Negative Slack，简称 TNS）累加全片所有违例端点的负裕量（正裕量不予抵消），刻画违例面广度。在 `code/test.py` 的 `500.0 ps` 周期测例中，三端点裕量分别为 `-70.0 ps`、`-30.0 ps` 与 `+230.0 ps`，故 `WNS = -70.0 ps`、`TNS = -100.0 ps`。工程上小 `TNS` 可靠局部调优收敛，若 `TNS` 高达数万皮秒则暴露宏观流水级过浅，须退回修改 RTL。同时须警惕早期统计“线负载模型”（Wireload Model，简称 WLM）仅凭扇出引脚数查表猜估连线 RC，缺失二维空间坐标；在纳米工艺互连延迟占比超六成的背景下极易失准，因此现代工业流程普遍采用读入粗略布图框架并内置快速布局估算曼哈顿线长的“拓扑物理感知综合”（Physical-Aware Synthesis）。

## 布图规划、供电网络与标准单元布局

门级网表移交物理设计引擎（商业主流为 Cadence Innovus 与 Synopsys IC Compiler II，开源代表为 OpenROAD）后，芯片正式踏入受二维几何、欧姆定律与光刻规则约束的硅片空间。物理设计前半程涵盖布图规划、电源分配网络与标准单元布局三步，如下图所示。

![布图规划与硬宏 Halo 保护圈、多层正交供电网络及标准单元全局与详细布局优化图。左栏展示外围 I/O 焊盘环、贴靠核心区边缘摆放并加装虚线 Halo 禁布保护圈的 SRAM 硬宏，以及直联底层标准单元行电源轨的顶层厚金属正交供电条带；右栏展示全局解析布局最小化半周长线长 HPWL 加密度惩罚项，以及合法化详细布局经站点成对交换将 6 单元超图总 HPWL 从 27.2 um 压降至 17.6 um 的过程。](fig/floorplan_pdn_placement.svg){width=94%}

第一步“布图规划”（Floorplanning）划定裸片尺寸（Die Size）、核心逻辑区（Core Area）长宽纵横比以及外围输入输出焊盘环（I/O Pad Ring）。核心区的初始“标准单元利用率”（Core Utilization）通常控制在 `60%` 至 `75%`，必须为后续插入数万颗时钟树缓冲器、时序驱动单元放大及金属绕线预留充足空间。在摆放大型硬宏（如多块高速缓存 SRAM 与模拟 IP）时须严守三项铁律。其一是贴靠核心区四周边缘与角落成组排布，将中央连续规整的大片通途留给数百万标准单元自由互连，避免硬宏横亘中央割裂走线；其二是将硬宏高密度数据地址引脚旋转朝向核心区中央；其三是在硬宏外围加装数微米宽的“禁布保护圈”（Halo / Keep-out Margin，如前图左栏红色虚线框所示），防止普通逻辑门紧贴硬宏边缘堵塞百余根 SRAM 引脚的出线通孔，并对硬宏间狭窄夹缝施加布局阻挡层以防形成高拥塞孤岛。

第二步架设全片“电源分配网络”（Power Delivery Network，简称 PDN）。从封装引脚到片内晶体管源极的供电路径包含寄生电阻 $R_{\text{PDN}}$ 与封装电感 $L_{\text{pkg}}$，数亿逻辑门在时钟沿同步翻转抽取瞬态大电流 $I(t)$ 时会引发静态与动态“电压降”（IR Drop），满足下式。

$$V_{\text{drop}}(t) = I(t)\cdot R_{\text{PDN}} + L_{\text{pkg}}\frac{\mathrm{d}I(t)}{\mathrm{d}t}$$

局部压降一旦逾越标称供电电压 $V_{\text{DD}}$ 的 `5%` 至 `10%`，晶体管栅源过驱动电压缩水便会令门延迟陡增并诱发建立时间违例。同时，细金属线若长期承载过高单向电流密度，高速导电电子持续撞击金属晶格原子（电子风效应）会令金属原子迁移，上游形成空洞断路、下游隆起晶须短路，即“电迁移”（Electromigration，简称 EM）老化失效。为此，PDN 利用芯片顶层超厚低阻金属层铺设纵横交错的粗宽 $V_{\text{DD}} / V_{\text{SS}}$ 供电条带（Straps），在交叉点经叠层通孔柱阵逐层垂直铆接到底层 `M1` 标准单元行水平公共电源地轨上，辅以空白处填充去耦电容单元（Decap），保障全片低阻稳压供电。

第三步“标准单元自动布局”（Placement）为数百万标准单元确定精确坐标 $(x_i, y_i)$，现代求解器普遍采用“先连续全局解析摊开、再离散合法化交换”的两步架构[^kahng-pd]，如前图右栏所示。

[^kahng-pd]: 超大规模集成电路布图规划、半周长线长（HPWL）解析全局布局、合法化详细布局、时钟树综合与全局详细布线的算法体系，参见 Andrew B. Kahng、Jens Lienig、Igor L. Markov 与 Jin Hu 合著《VLSI Physical Design, From Graph Partitioning to Timing Closure》（第 2 版），Springer 出版。

在“全局布局”（Global Placement，如 `RePlAce` 算法）中，求解器暂且松弛离散网格不重叠约束，极小化多引脚网表超边 $e \in E$ 外接矩形的“半周长线长”（Half-Perimeter Wirelength，简称 HPWL），定义如下式所示。

$$\text{HPWL}(x, y) = \sum_{e \in E} \left[ \left(\max_{u \in e} x_u - \min_{u \in e} x_u\right) + \left(\max_{u \in e} y_u - \min_{u \in e} y_u\right) \right]$$

对二引脚与三引脚网线，$\text{HPWL}$ 精确等于直角曼哈顿斯坦纳最小树线长。为防止单纯极小化线长导致所有单元坍缩重叠至同一点，解析布局器用平滑对数指数和逼近 $\text{HPWL}$，并将单元面积类比为正电荷建立二维网格“密度惩罚势能项” $D(x, y)$，用加速梯度法联合求解 $\min_{x,y}\big[\widetilde{\text{HPWL}}(x,y) + \lambda D(x,y)\big]$，随权重 $\lambda$ 递增将团聚单元均匀推展至全核心区并拉近紧密互连簇。随后，“合法化与详细布局”（Legalization and Detailed Placement）将连续坐标就近对齐至等高标准单元行（Row）与整数站点（Site）消除全部重叠，再通过相邻单元成对交换（Pairwise Swap）与局部滑移进一步削减线长。配套代码 `code/synth_phys_design.py` 演示了超图 `HPWL` 计算与成对交换优化。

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

如 `code/test.py` 实测所示，上下两行六个合法站点上的单元 `C0` 至 `C5` 初始交叉摆放总 `HPWL` 为 `27.2 um`；经 `3` 次成对站点交换聚拢耦合超边簇后，总 `HPWL` 压降至 `17.6 um`（线长与连线电容削减 `35.3%`）。

## 时钟树综合、布线签核与开源 EDA 生态

标准单元落定精确坐标后，物理设计后半程依次推进时钟树综合、两阶段自动布线、三维寄生提取与静态时序签核收敛，如下图所示。

![平衡时钟树综合、全局与详细两步自动布线、STA 双端缓冲收敛与全开源 RTL-to-GDSII 工具链图。左栏展示时钟树综合 CTS 生成对称缓冲树严控时钟偏斜、全局布线依据 GCell 拥塞图引导详细布线满足 DRC 规则并提取 SPEF 寄生 RC，以及在 500 ps 周期下借有用正偏斜助长路径达标并向两条短路径分别插入 1 颗与 2 颗延迟缓冲器消除保持违例；右栏展示 Chisel 与 RISC-V 经 Yosys、OpenROAD 与开源 130 nm PDK 生成 GDSII 的全开源敏捷流片栈。](fig/cts_routing_sta_openeda.svg){width=94%}

全片同步时钟驱动数十万至数百万颗触发器，若当作普通数据网直连布线，庞大扇出电容与长线电阻将令时钟边沿严重平缓退化，并使近端与远端触发器产生数百皮秒的到达时差。故必须在真实布局坐标确定后先行执行“时钟树综合”（Clock Tree Synthesis，简称 CTS），生成上升下降延迟对称的 H 树或负载平衡多级时钟缓冲树，对齐时钟源到各叶节点触发器的插入延迟。设捕获触发器与发射触发器的时钟到达时间分别为 $t_{\text{clk,cap}}$ 与 $t_{\text{clk,launch}}$，两者之差定义为空间路径差异引起的“时钟偏斜”（Clock Skew），即 $\delta_{\text{skew}} = t_{\text{clk,cap}} - t_{\text{clk,launch}}$；锁相环噪声与电源纹波引发的周期边沿随机晃动则称为“时钟抖动”（Clock Jitter），直接从有效周期中扣除。计入时钟偏斜后，同步路径必须同时满足建立时间不等式与保持时间不等式，如下列两式所示。

$$T_{\text{clk}} + \delta_{\text{skew}} \ge t_{\text{cq}} + t_{\text{comb,max}} + t_{\text{setup}}$$

$$t_{\text{cq}} + t_{\text{comb,min}} \ge t_{\text{hold}} + \delta_{\text{skew}}$$

观察两式中的 $\delta_{\text{skew}}$ 可见其双刃剑效应。正偏斜（$\delta_{\text{skew}} > 0$，捕获时钟晚到）能拓宽左端有效周期，工程上常借受控“有用偏斜”（Useful Skew）挽救关键长路径的建立违例；但正偏斜同时抬高了保持不等式右端门槛，极易在短路径上诱发保持违例！

时钟网优先锁定走线后，“自动布线”（Routing）分两阶段连通数千万根信号网。第一阶段“全局布线”（Global Routing）将各金属层划分为粗粒度网格单元（`GCell`），统计边界轨道容量与走线需求生成二维拥塞热力图（Congestion Map），通过斯坦纳树与拆线重布规划无溢出的跨层粗走廊；第二阶段“详细布线”（Detailed Routing）在奇偶层正交交替优先走线方向（如偶数层专走水平线、奇数层专走垂直线，转弯通过打通孔换层）的金属轨道上精确走线打孔，清零最小线距、最小金属面积、通孔包边与等离子刻蚀电荷积累击穿薄栅氧的“天线效应”（Antenna Effect，由布线器自动跳上高层短金属线或就近插入反偏泄放二极管化解）等上千条设计规则（`DRC`）违例。

布线完成后，寄生提取引擎提取三维金属电阻与邻线耦合电容并输出“标准寄生交换格式”（SPEF）网表，交由签核静态时序分析（Signoff STA，商业标杆为 PrimeTime，开源为 `OpenSTA`）在快慢多工艺角下做终审。残余违例严格遵循“先修建立、后修保持”闭环收敛。建立违例靠高驱动替换与低阈值 `LVT` 原位升级消除；而快角下的保持违例因不等式不含周期 $T_{\text{clk}}$、流片后降频丝毫无救，必须在短路径分支上精准插入小尺寸延迟缓冲器垫高 $t_{\text{comb,min}}$，同时确保新增最大延迟不破坏慢角建立裕量。配套代码 `code/synth_phys_design.py` 中的 `close_timing_with_hold_buffers` 定量演示了该闭环。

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

如 `code/test.py` 所示，在 `500.0 ps` 周期下，长路径 `P_crit` 借 `+30.0 ps` 有用正偏斜令建立裕量达 `+10.0 ps` 收敛；短路径 `P_short1`（偏斜 `+20.0 ps`）与 `P_short2`（偏斜 `+45.0 ps`）受正偏斜冲击分别产生 `-5.0 ps` 与 `-38.0 ps` 保持违例，自动插入 `1` 颗与 `2` 颗延迟缓冲器（快角 `22.0 ps`、慢角 `38.0 ps`）后，保持裕量恢复至 `+17.0 ps` 与 `+6.0 ps`，慢角建立裕量仍留有 `+322.0 ps` 与 `+344.0 ps`，全部路径圆满收敛。

近年来，开源社区打破商业闭源工具与保密协议 PDK 壁垒，建成了前图右栏所示的全开源 RTL-to-GDSII 软硬件生态[^openroad]。前端借助 **Chisel** / SpinalHDL 等敏捷硬件构造语言参数化生成可综合 Verilog，繁荣了 `PicoRV32`、`Ibex`、`CVA6` 至乱序核“香山”等 **RISC-V SoC** 开源设计；综合阶段由 **Yosys** 解析 Verilog 并调用伯克利 **ABC** 引擎完成 AIG 化简与标准单元映射；物理设计阶段由 **OpenROAD** 在统一内存数据库之上全自动无人值守地串联布图供电、`RePlAce` 解析布局、`TritonCTS` 时钟树、`TritonRoute` 详细布线、`OpenRCX` 寄生提取与 `OpenSTA` 时序签核；配合完全公开库文件与光刻规则的 **SkyWater `130 nm`**（`sky130`）及 **IHP `130 nm`**（`sg13g2`）开源可制造 PDK，高校教学与研发团队得以在普通计算机上跑通从 RTL 直达 `GDSII` 的完整芯片实现并参与 `Tiny Tapeout` 等敏捷拼车流片（第 3.6.5 节）。

[^openroad]: 开源综合器 Yosys 与全自动物理实现平台 OpenROAD 的架构设计，参见 Clifford Wolf《Yosys Open SYnthesis Suite》手册及 Tutu Ajayi 等发表于《DAC》的《Toward an Open-Source Digital Flow, First Learnings from the OpenROAD Project》。

## 本节核心问题参考解答

关于不可综合仿真语法的物理根源、逻辑综合三阶段变换及 SDC 时序例外的作用。硅片数字电路由固定互连的组合门与边沿触发器组成，无精确等待固定纳秒（`#5` 延时随 PVT 漂移）、上电无复位赋初态（`initial` 块）或流片后动态增减门数（运行时变量上界循环）的硬件原语，故唯有边沿触发、完备组合分支与编译期定界展开循环组成的可综合 RTL 子集可物理落地。综合器读取 RTL、SDC 与 `.lib` 后，先翻译为工艺无关的 `GTECH` 通用网表，再在与非图（`AIG`）上执行常数传播、布尔化简与公共子表达式提取，最后用动态规划树覆盖映射为具体标准单元与驱动档位。SDC 伪路径 `set_false_path` 与多周期路径 `set_multicycle_path` 豁免异步同步器、静态配置及多拍慢通路，避免综合器在非单拍路径上盲目堆砌高驱动与高漏电单元。

关于加法器帕累托权衡、寄存器重定时收益及 WNS 与 TNS 的解读。同一行为级加法在宽松周期下映射为面积与延迟均 $O(n)$ 的行波进位加法器（`RCA`），在苛刻周期下映射为延迟 $O(\log_2 n)$ 而连线与面积递增的 `Brent-Kung` 或 `Kogge-Stone` 并行前缀树，构成面积延迟帕累托前沿。寄存器重定时跨组合逻辑子块前移或后移内部流水线触发器以均衡相邻级延迟，在不增加外部拍数的前提下缩短最小周期。时序报告中，最差负裕量（`WNS`）标定最慢单路径主频缺口，总负裕量（`TNS`）累加全部违例端点负裕量衡量违例广度。传统统计线负载模型（`WLM`）因无二维坐标在纳米互连主导下失准，现代流程普遍升级为带粗略坐标的拓扑物理感知综合。

关于硬宏贴边与 Halo 准则、正交供电网防压降电迁移及两步标准单元布局原理。大型 SRAM 硬宏含低层金属阻挡，须贴靠核心区边缘角落、引脚朝向中央并加装 `Halo` 禁布保护圈，以留出中央连续标准单元走线区并防引脚拥塞。电源分配网络（`PDN`）靠顶层超厚低阻金属纵横正交条带经通孔柱阵直联底层 `M1` 电源轨，抑制瞬态大电流引发的电压降（$V_{\text{drop}} = I R + L\,\mathrm{d}I/\mathrm{d}t$）与高电流密度电子风引发的电迁移失效（`EM`）。标准单元布局先经全局布局松弛网格，解析极小化超边外接框半周长线长（`HPWL`）加静电密度惩罚将单元均匀摊开，再经合法化对齐行站点并由详细布局成对交换缩减线长。

关于时钟树控偏斜、建立保持缓冲器收敛闭环及 `Yosys + OpenROAD` 分工。高扇出同步时钟须在布局坐标落定后经时钟树综合（`CTS`）生成对称平衡缓冲树，严控时钟偏斜 $\delta_{\text{skew}} = t_{\text{clk,cap}} - t_{\text{clk,launch}}$。经 `GCell` 拥塞规划的全局布线与正交轨道 `DRC` 合规的详细布线后，提取 `SPEF` 寄生 RC 送入 `STA` 核验建立约束 $T_{\text{clk}} + \delta_{\text{skew}} \ge t_{\text{cq}} + t_{\text{comb,max}} + t_{\text{setup}}$ 与保持约束 $t_{\text{cq}} + t_{\text{comb,min}} \ge t_{\text{hold}} + \delta_{\text{skew}}$。正偏斜虽可助长路径建立收敛，却会抬高短路径保持门槛；工程先修完建立违例，再向保持违例短路径精准插入延迟缓冲器垫高 $t_{\text{comb,min}}$ 实现双端收敛。开源工具链中，`Chisel` 与 `RISC-V` 生成的 Verilog 经 `Yosys + ABC` 综合映射后，由 `OpenROAD` 自动完成布图供电、`RePlAce` 布局、`TritonCTS`、`TritonRoute` 与 `OpenSTA` 签核，结合 `SkyWater 130 nm` 与 `IHP 130 nm` 开源 PDK 导出 `GDSII` 敏捷流片。

## 参考来源

- Andrew B. Kahng, Jens Lienig, Igor L. Markov, Jin Hu，《VLSI Physical Design, From Graph Partitioning to Timing Closure》（第 2 版），Springer 出版，2022 年（涵盖布图规划、半周长线长 HPWL 解析与详细布局、时钟树综合、全局详细布线及寄生时序收敛的现代物理设计权威教材）。
- Neil H. E. Weste, David Money Harris，《CMOS VLSI Design, A Circuits and Systems Perspective》（第 4 版），Addison-Wesley 出版，2010 年（加法器面积延迟帕累托拓扑、电源网络压降与电迁移及数字后端方法学经典教材）。
- Giovanni De Micheli，《Synthesis and Optimization of Digital Circuits》，McGraw-Hill 出版，1994 年；以及 Robert K. Brayton 等，《Multilevel Logic Synthesis》，发表于《Proceedings of the IEEE》，1990 年（多级布尔化简、AIG 重写与工艺映射奠基文献）。
- Charles E. Leiserson, James B. Saxe，《Retiming Synchronous Circuitry》，发表于《Algorithmica》，1991 年（跨组合逻辑移动触发器均衡流水级周期的寄存器重定时奠基论文）。
- Clifford Wolf，《Yosys Open SYnthesis Suite》技术手册；Tutu Ajayi 等，《Toward an Open-Source Digital Flow, First Learnings from the OpenROAD Project》，发表于《DAC》，2019 年；以及 SkyWater `sky130` 与 IHP `sg13g2` 开源 PDK 规范。
