# 低功耗 SoC 与芯粒集成

沿着前五节从工艺设计套件、寄存器传输级设计、逻辑综合、物理布局布线直至流片签核的链条走下来，单颗数字芯片的功能收敛与时序闭合已具备完整的工程支点。一旦把芯片放入真实部署环境，计算谱系两端便会同时撞上尺度相反却同样刚性的物理边界。在智能手表、无线耳机与移动终端等边缘侧场景，毫瓦级至数瓦的电池供电与无风扇被动散热构成了严苛的功率封顶；自登纳德缩放定律（Dennard Scaling，晶体管尺寸按比例缩小后同步等比下调供电电压，使单位芯片面积功率密度保持恒定的经典缩放规律）在深亚微米节点失效后，受限于亚阈值漏电流的指数抬升，晶体管阈值电压难以随几何尺寸同比例微缩，供电电压长期停滞在 0.70 V 至 0.90 V 附近。单位面积晶体管数量翻倍直接转化为单位面积热流密度翻倍，任何现代芯片都无法在全片晶体管同时高频翻转的条件下避免热失控，每时每刻都有相当比例的硅面积被迫降频或断电静默，这一物理约束被称为“暗硅效应”（Dark Silicon）。而在云端人工智能训练与推理加速卡场景，算力芯片向外扩张硅面积时又正面撞上步进光刻机约 $26\ \text{mm} \times 33\ \text{mm} = 858\ \text{mm}^2$ 的光刻掩膜视场极限（Reticle Limit），叠加第 3.6.5 节揭示的大尺寸单裸片良率坍塌规律，依靠单一巨型硅片堆叠晶体管的路线彻底受阻。

跨越这两道物理边界，要求设计者严格区分瞬时功率（Power，单位瓦特 $\text{W}$，决定供电网瞬态压降与封装散热上限）与单次操作能量（Energy，单位焦耳 $\text{J}$ 或皮焦 $\text{pJ}$，即功率在任务执行时间上的积分，决定终端电池续航与数据中心电费账单）。盲目压低电压虽能缩减瞬时功率，一旦令执行周期过度拉长，静态漏电对时间的积分反而会推高单次任务总能耗。现代芯片工程由此建立起纵贯四层的协同体系，在微结构层靠异构集群与专用加速器摊销指令控制开销，在电路层靠时钟门控、动态调频调压与近阈值计算逼近最低能量点，在子系统实现层借电源门控与多电压域切断静态漏电，在封装层借芯粒切分与二维半、三维互连突破单裸片极限。

## 异构片上系统与专用加速器的能量账本

在单核频率红利耗尽与暗硅约束下，终端与云端主控芯片普遍演进为异构片上系统（System-on-Chip，简称 SoC，将多类处理器核、专用加速器、共享缓存与外设接口集成于统一架构的系统芯片）。在通用中央处理器（Central Processing Unit，简称 CPU）集群内，现代 SoC 广泛采用共享同一指令集（如 ARMv9 或 RISC-V）的大小核架构。高性能乱序大核（衔接第 3.2 节）配备宽取指译码、深重排序缓冲（Reorder Buffer，简称 ROB，按程序顺序提交乱序执行结果的核心队列）、多级分支预测与大容量私有二级缓存，并选用驱动强而漏电偏高的低阈值电压（Low Threshold Voltage，简称 LVT）标准单元库实现（衔接第 3.6.1 节），专职应对应用冷启动与前台交互等突发单线程重负载；高能效小核采用窄发射顺序或轻度乱序流水线，裁撤昂贵的深层推测结构并选用低漏电标准阈值电压（Standard Threshold Voltage，简称 SVT）单元库，仅占大核约四分之一面积与数分之一每指令能耗，长时承载后台常驻服务。由于大小核共享统一指令集与缓存一致性域，第 4.1 节操作系统能量感知调度（Energy-Aware Scheduling，简称 EAS）可在微秒级时间内经片上缓存完成线程上下文无缝迁移，无需写回片外内存。

面对三维图形渲染、深度神经网络张量乘加、相机传感器原始图像降噪与超高清视频编解码等高数据并行任务，SoC 进一步集成了图形处理器（Graphics Processing Unit，简称 GPU）、神经网络处理器（Neural Processing Unit，简称 NPU，面向矩阵与卷积张量运算定制的计算引擎）、图像信号处理器（Image Signal Processor，简称 ISP，实时处理传感器像素流的硬件流水线）等“领域专用加速器”（Domain-Specific Accelerator，简称 DSA，针对特定算法域定制数据通路与存储层次的硬件模块）[^366-horowitz-2014]。专用加速器能在同工艺下比通用乱序核取得 10 倍至 100 倍的每瓦算力（十亿次操作每秒每瓦，简称 GOPS/W）跃升，物理根源直接体现在单条指令的能量分解账本中，如下图所示。

![异构片上系统分级互连架构与通用乱序核对比领域专用加速器的单次乘加能量分解。](fig/hetero_soc_dsa.svg){width=92%}

在纳米互补金属氧化物半导体（Complementary Metal-Oxide-Semiconductor，简称 CMOS）工艺下，算术逻辑门完成一次 16 位浮点或 32 位整数乘加（Multiply-Accumulate，简称 MAC）仅耗能约 0.8 pJ。然而通用乱序超标量核每执行一条标量乘加指令，需在组相联指令缓存读取、多路译码、物理寄存器重命名、内容可寻址发射队列广播唤醒与 ROB 状态维护上付出约 64.0 pJ 控制开销，再在多端口通用寄存器堆读写与一级数据缓存组相联标签比对（衔接第 3.3 节）上付出约 27.2 pJ 访存开销。三项合计达 92.0 pJ，纯算术有效能量仅占 0.87%，逾 99% 的电能都在为通用编程模型与动态推测调度买单。

[^366-horowitz-2014]: 纳米 CMOS 工艺下指令控制、缓存访问与基础算术运算的皮焦级能量分解数据，参见 Mark Horowitz 在 2014 年国际固态电路会议（ISSCC）发表的《Computing's Energy Problem (and what we can do about it)》，以及 John L. Hennessy 与 David A. Patterson《A New Golden Age for Computer Architecture》。

领域专用加速器通过三项微结构改造削除了非计算开销。第一是宽阵列共享控制，单次取指译码同时广播驱动成百上千个处理单元（Processing Element，简称 PE），把单次乘加分摊的控制能耗压至 0.45 pJ。第二是省去分支预测、重命名与硬件缓存标签检索，改由编译器静态规划数据步调，按确定地址直接读写近端“暂存器存储器”（Scratchpad SRAM，由软件显式管理地址的无标签静态随机存取存储器，Static Random-Access Memory，简称 SRAM）。第三是引入脉动阵列（Systolic Array）局部寄存器直连，使激活值、权重与累加部分和在相邻处理单元间经数微米局部连线逐拍接力传递，免除反复读写远端存储体，将存储访问能耗压至 1.05 pJ。下面的 `compare_core_vs_dsa_energy` 函数定量核算了二者的能量账本与每瓦算力收益。

```python
def compare_core_vs_dsa_energy(mac_pj=0.8, ooo_ctrl_pj=64.0, ooo_mem_pj=27.2,
                               dsa_ctrl_pj=0.45, dsa_sram_pj=1.05):
    """对比通用乱序核与领域专用加速器完成单次乘加运算的能量分解与每瓦算力。"""
    e_ooo = mac_pj + ooo_ctrl_pj + ooo_mem_pj
    e_dsa = mac_pj + dsa_ctrl_pj + dsa_sram_pj
    return {
        "ooo_total_pj": round(e_ooo, 2),
        "dsa_total_pj": round(e_dsa, 2),
        "ooo_compute_ratio": round(mac_pj / e_ooo, 4),
        "dsa_compute_ratio": round(mac_pj / e_dsa, 4),
        "ooo_gops_per_w": round(1000.0 / e_ooo, 2),
        "dsa_gops_per_w": round(1000.0 / e_dsa, 2),
        "efficiency_gain_x": round(e_ooo / e_dsa, 2),
    }
```

核算表明，完成同样 0.8 pJ 的乘加运算，通用乱序核总能耗为 92.0 pJ（10.87 GOPS/W）；专用加速器压降至 2.3 pJ，纯算术能量占比升至 34.78%，每瓦算力达 434.78 GOPS/W，同制程下实现 40.0 倍能效提升。

在片上互连层（衔接第 3.5.3 节与第 3.5.4 节），需共享虚拟内存的大小核 CPU 与加速器接入带监听过滤器（Snoop Filter，利用目录表精确记录缓存行驻留分布以拦截向无关核心发出的无效一致性广播）的高级微控制器总线架构一致性枢纽接口（AMBA Coherent Hub Interface，简称 AMBA CHI）；而 ISP、编解码与直接内存访问（Direct Memory Access，简称 DMA）等大块顺序流外设则经非一致性高级可扩展接口（Advanced eXtensible Interface，简称 AXI）或片上网络（Network-on-Chip，简称 NoC）绕开监听域。两路流量共同汇聚于大容量片上共享“系统级末级缓存”（System-Level Cache，简称 SLC），以数皮焦的片上 SLC 交接替代数十皮焦的片外低功耗双倍数据率动态随机存取存储器（Low-Power Double Data Rate Dynamic Random-Access Memory，简称 LPDDR DRAM，衔接第 3.4 节）读写，可削减整机 40% 至 60% 的片外访存功耗。

## 时钟门控、动态调频调压与近阈值计算

在微结构层削减冗余翻转电容后，进一步压低活跃电路能耗需深入 CMOS 物理功耗方程。供电电压 $V_{\text{DD}}$ 与主频 $f$ 下的总瞬时功耗 $P_{\text{total}}$ 由三项构成，如下式所示。

$$P_{\text{total}} = P_{\text{dyn}} + P_{\text{leak}} + P_{\text{short}} = \alpha C_{\text{load}} V_{\text{DD}}^2 f + V_{\text{DD}} I_{\text{leak}} + P_{\text{short}}$$

式中 $P_{\text{dyn}} = \alpha C_{\text{load}} V_{\text{DD}}^2 f$ 为电容充放电“动态翻转功耗”（$\alpha$ 为每周期平均充电翻转活动因子，$C_{\text{load}}$ 为栅极、源漏结与金属互连总电容）；$P_{\text{leak}} = V_{\text{DD}} I_{\text{leak}}$ 为截止态亚阈值热扩散、超薄栅氧量子隧穿与漏致势垒降低（Drain-Induced Barrier Lowering，简称 DIBL）共同构成的“静态漏电功耗”；$P_{\text{short}}$ 为输入跳变途中上下拉管短暂共导的短路功耗（后端签核严控信号转换时间下低于总功耗的 5% 至 10%）。

针对动态功耗中的活动因子 $\alpha$，前端综合与时钟树综合（衔接第 3.6.4 节）首先部署多级“门控时钟”（Clock Gating）。高频时钟网络每拍全网翻转，占全片动态功耗的 25% 至 40%。在时钟树根干分支与末端寄存器组入口插入集成门控时钟单元（Integrated Clock Gating，简称 ICG），利用低电平透明锁存器在时钟低半周采样使能信号、再驱动与门放行高半周时钟脉冲，既防止组合逻辑使能毛刺切割出窄脉冲触发亚稳态，又能在模块逐拍空闲时截断下游时钟翻转使局部 $\alpha$ 归零，兼具单拍唤醒与零状态丢失优势。

当负载整体回落无需峰值主频时，更强劲的杠杆是同步调节 $V_{\text{DD}}$ 与 $f$ 的“动态电压频率调节”（Dynamic Voltage and Frequency Scaling，简称 DVFS，对应操作系统性能状态 P-state）。设任务含 $N_{\text{cyc}}$ 拍，执行耗时 $T_{\text{op}} = N_{\text{cyc}} / f_{\text{max}}(V_{\text{DD}})$，略去次要短路项并记任务累计有效翻转电容 $C_{\text{eff}} = N_{\text{cyc}} \alpha C_{\text{load}}$，可得单次操作总能量方程。

$$E_{\text{total}}(V_{\text{DD}}) = E_{\text{dyn}}(V_{\text{DD}}) + E_{\text{leak}}(V_{\text{DD}}) = C_{\text{eff}} V_{\text{DD}}^2 + V_{\text{DD}} I_{\text{leak}}(V_{\text{DD}}) \frac{N_{\text{cyc}}}{f_{\text{max}}(V_{\text{DD}})}$$

单纯降频不降压仅压低瞬时功率，因耗时同比例拉长，动态能量 $E_{\text{dyn}} = C_{\text{eff}} V_{\text{DD}}^2$ 保持不变；唯有联动片外电源管理芯片（Power Management Integrated Circuit，简称 PMIC）与片上锁相环（Phase-Locked Loop，简称 PLL）同步下调 $V_{\text{DD}}$，动态能量才会按电压平方律大幅下降（电压减半则动态能量立降 75%）。工程上切换 DVFS 档位须严守时序顺序：升频必须先指令 PMIC 升压、待片上轨稳压达标后再调高 PLL 主频；降频必须先调低 PLL 主频、放宽周期余量后再降压，杜绝过渡期建立时间违例。继续向下探底供电电压时，便会触发动态能量下降与静态漏电积分反超的博弈，如下图所示。

![多级门控时钟与动态调频调压机制及供电电压缩放下的近阈值最低每操作能量点曲线。](fig/dvfs_ntc_mep.svg){width=92%}

依据樱井 $\alpha$-幂律模型，超阈值区最高主频满足 $f_{\text{max}} \propto (V_{\text{DD}} - V_{\text{th}})^{\gamma} / V_{\text{DD}}$（$\gamma \approx 1.3$）。一旦 $V_{\text{DD}}$ 跌破阈值电压 $V_{\text{th}}$ 进入深亚阈值区（$V_{\text{DD}} < V_{\text{th}}$），强反型导电沟道消失，导通退化为指数衰减的微弱热扩散电流，主频呈指数级跌落，周期 $T_{\text{op}}$ 拉长数十至上百倍，令静态漏电在漫长窗口内的时间积分 $E_{\text{leak}}$ 急剧上升并反超动态节省额[^366-dreslinski-2010]。

[^366-dreslinski-2010]: 近阈值计算（NTC）的能量延迟曲线、工艺涨落机理与低电压存储综述，参见 Ronald G. Dreslinski、David Blaauw、Dennis Sylvester 与 Trevor Mudge 等发表于《Proceedings of the IEEE》（2010 年）的《Near-Threshold Computing, Reclaiming Moore's Law Through Energy Efficient Integrated Circuits》。

两项叠加使总能量呈现非对称 U 形谷底。供电电压位于阈值稍上方（$V_{\text{th}} + 50\ \text{mV}$ 至 $150\ \text{mV}$，约 0.40 V 至 0.55 V）的区间称为“近阈值计算”（Near-Threshold Computing，简称 NTC）区间，全局“最低每操作能量点”（Minimum Energy Point，简称 MEP）正落于此，既较标称电压削减 60% 至 75% 总能量，又保留数百兆赫兹实用主频（仅慢 4 至 8 倍，易借多核并行补齐吞吐）。下面的 `find_cmos_mep` 函数定量扫描电压并定位最低能量点。

```python
def find_cmos_mep(vdd_list, v_th=0.35, c_eff_pf=120.0, n_cycles=40,
                  k_freq_ghz=4.2, alpha_exp=1.3, i_leak0_ua=45.0):
    """扫描供电电压并计算动态能量、漏电能量与近阈值最低每操作能量点（MEP）。"""
    u_t, v_dibl = 0.036, 0.45
    curve = []
    for vdd in vdd_list:
        v_ov = u_t * math.log1p(math.exp((vdd - v_th) / u_t))
        f_ghz = k_freq_ghz * (v_ov ** alpha_exp) / vdd
        t_op_ns = n_cycles / f_ghz
        e_dyn_pj = c_eff_pf * (vdd ** 2)
        i_leak_ma = (i_leak0_ua * 1e-3) * math.exp(vdd / v_dibl)
        e_leak_pj = vdd * i_leak_ma * t_op_ns
        curve.append({
            "vdd": round(vdd, 2),
            "f_ghz": round(f_ghz, 4),
            "e_dyn_pj": round(e_dyn_pj, 2),
            "e_leak_pj": round(e_leak_pj, 2),
            "e_total_pj": round(e_dyn_pj + e_leak_pj, 2),
        })
    mep = min(curve, key=lambda pt: pt["e_total_pj"])
    return {"curve": curve, "mep": mep}
```

在 $V_{\text{th}} = 0.35\ \text{V}$ 参数下，标称 0.90 V 时主频 2.145 GHz，动态能量 97.20 pJ 远超漏电 5.58 pJ，总能量 102.78 pJ；降至近阈值 0.40 V 时主频 0.259 GHz，动态能量降至 19.20 pJ、漏电 6.75 pJ，达全局最低点 25.95 pJ（省能 74.8%）；再压至亚阈值 0.30 V 则主频跌至 0.026 GHz，耗时拉长至 1516.7 ns，漏电积分升至 39.88 pJ 反超动态项（10.80 pJ），总能量反弹至 50.68 pJ。

近阈值落地须攻克两道电路障碍。第一是“随机掺杂涨落”（Random Dopant Fluctuation，简称 RDF，纳米沟道离散杂质原子数的统计波动）使阈值呈现 $\sigma_{V_{\text{th}}} \propto 1/\sqrt{W L}$ 偏移，近阈值微弱过驱动下电流对 $V_{\text{th}}$ 漂移高度敏感，门延迟标准差扩大 5 至 10 倍，须借关键管尺寸放大、限制叠管层数与统计静态时序签核收敛。第二是六管（6T）SRAM 低压稳定性退化：读周期需下拉管强于访问管以防预充位线抬翻内部 0 节点（读破坏），写周期又需访问管强于上拉管以拉低内部 1 节点；0.60 V 以下交叉耦合反相器蝴蝶曲线“静态噪声容限”（Static Noise Margin，简称 SNM）显著萎缩，形成限制全片降压的最低工作电压门槛。工程上对一级缓存或寄存器堆改用增设两颗独立串联读缓冲管与专用读字线、读位线的八管（8T）读写分离单元，令读位线放电回路彻底与内部交叉耦合存储节点解耦，读周期抗扰度等同于静态保持态；对大容量 6T 缓存则配读写辅助电路，读周期施字线降压削弱访问管，写周期施电容耦合负位线（Negative Bitline）增大访问管过驱动以保障可靠改写。

## 电源门控与多电压域统一功耗意图实现

门控时钟与 DVFS 降低了活跃态能耗，但只要供电轨 $V_{\text{DD}}$ 仍接通，空闲模块的亚阈值与栅氧漏电流 $I_{\text{leak}}$ 依旧持续流失。当大核、GPU 或 NPU 进入毫秒级以上长空闲时，必须启用“电源门控”（Power Gating，基于多阈值工艺 Multi-Threshold CMOS，简称 MTCMOS），从供电回路切断漏电，其核心结构如下图所示。

![电源门控高阈值头开关菊花链切断虚拟电源轨漏电及保持触发器与隔离单元协同结构。](fig/power_gating_cells.svg){width=92%}

电源门控在常通电源网 $V_{\text{DD}}$ 与模块内部“虚拟电源轨” $V_{\text{VDD}}$ 之间阵列化串联大宽长比高阈值电压（High Threshold Voltage，简称 HVT）PMOS“头开关管”（Header Switch）；对称方案是在虚拟地与真实地间串联高阈值 NMOS“尾开关管”（Footer Switch），工业级芯片多用头开关以维持全片统一的零电位公共地参考面。工作期闭合头开关供电，休眠期关断头开关即可截断逾 95% 的静态漏电。头开关总宽度设计存在明确折中：开关总宽越大，导通电阻 $R_{\text{on}}$ 越小，活跃态虚拟轨静态压降与逻辑门附加延迟越低（通常严控面积开销在 5% 至 8% 以内、逻辑速度损失低于 3%）；若盲目加大开关管宽度，则会抬升休眠残余漏电与开关栅极充放电能耗。

唤醒断电模块时，若同时闭合全部头开关，干涸的虚拟轨与去耦电容瞬态大电流充电会激起“涌浪电流”（Inrush Current），在封装电感与供电网上引发剧烈电压跌落并危及邻近常开域。后端实现故将头开关串成“菊花链”（Daisy Chain），先分段导通窄弱导引开关缓慢预充抬压，待压差缩小后再闭合主开关阵列。设状态保存与唤醒重充电总耗能为 $E_{\text{wakeup}}$，通断电态漏电功率分别为 $P_{\text{leak,on}}$ 与 $P_{\text{leak,off}}$，唯有预计空闲时长 $T_{\text{idle}}$ 超过下式“盈亏平衡空闲时间” $T_{\text{breakeven}}$，断电才有净能量收益。

$$T_{\text{idle}} > T_{\text{breakeven}} = \frac{E_{\text{wakeup}}}{P_{\text{leak,on}} - P_{\text{leak,off}}}$$

单颗 SoC 划分出多个电压各异或可独立关断的电源域后，跨域信号直连会引发模拟级电学故障，后端必须在特定边界或域内植入下表归纳的三类专用低功耗标准单元。

| 专用低功耗单元 | 化解的跨域电学故障机理 | 核心电路拓扑与供电轨连接 | 物理插入位置与控制时序约束 |
|---|---|---|---|
| 隔离单元（Isolation Cell，简称 ISO） | 可关断域断电后输出悬空呈不定中间电位，直驱下游常开域反相器会令上下拉管同时半导通，产生直通短路大电流（Crowbar Current）与逻辑误翻转 | 常开轨供电的带使能钳位与门（钳逻辑 0）、或门（钳逻辑 1）或保持锁存器 | 插在源域可断电而宿域仍通电的跨边界路径上，须在源域切断头开关前先行拉起钳位使能 |
| 电平转换器（Level Shifter） | 低压域（如 0.50 V）高电平直驱高压域（如 0.75 V）逻辑门时，高压 PMOS 栅源反偏不足无法彻底关断，产生静态直通漏电并劣化时序 | 低转高（L2H）采用高低双电源轨交叉耦合再生抬升电路；高转低（H2L）采用单低压轨耐过压栅输入缓冲器 | 插在标称供电电压不等或因独立调压产生跨压差的两个电源域交界处 |
| 状态保持触发器（Retention Flip-Flop，简称 RFF） | 断电会抹除普通触发器状态，若每次休眠均经总线搬移至常开 SRAM 备份则耗时耗能过高 | 在主从触发器内增设由细常开轨供电的高阈值微漏电“气球锁存器”（Balloon Latch） | 原位替换可关断域关键控制寄存器，断电前发保存脉冲锁存，上电稳压后发恢复脉冲单拍原地回填 |

为避免手工修改功能 RTL 代码出错，业界采用 IEEE 1801“统一功耗格式”（Unified Power Format，简称 UPF）标准[^366-flynn-2007]，以独立脚本声明电源域、头开关连接、边界策略及枚举全体合法供电组合的“电源状态表”（Power State Table）。综合器、布局布线器与低功耗静态规则检查器（Conformal Low Power，简称 CLP）读取 UPF 后自动插入专用单元并完成多电压时序签核，跨电压转换与软硬件休眠状态机如下图所示。

![多电压域跨压电平转换配置与操作系统协同硬件电源管理控制器的分层休眠状态机。](fig/upf_sleep_fsm.svg){width=92%}

[^366-flynn-2007]: 多电压域与电源门控物理实现、三类专用单元结构及 UPF 签核方法学，参见 David Flynn、Rob Aitken、Alan Gibbons 与 Kaijian Shi 合著的《Low Power Methodology Manual, For System-on-Chip Design》（Springer 出版）及 IEEE Std 1801 UPF 标准。

下面的 `analyze_upf_power_domains` 函数依据 UPF 电源状态集合推导各域盈亏平衡时间及跨边界单元需求：只要宿域活跃态集合并非源域活跃态集合的子集，即存在“源断电而宿通电”状态，必插隔离单元。

```python
def analyze_upf_power_domains(domains, crossings):
    """根据 UPF 电源状态集合推导边界隔离单元、电平转换器需求与断电盈亏平衡时间。"""
    breakeven_ms = {}
    for name, d in domains.items():
        if d["switchable"]:
            saved_mw = d["p_leak_on_mw"] - d["p_leak_off_mw"]
            breakeven_ms[name] = round(d["e_wakeup_uj"] / saved_mw, 2)
    rules = []
    for src, dst in crossings:
        ds, dd = domains[src], domains[dst]
        need_iso = not set(dd["on_states"]).issubset(set(ds["on_states"]))
        if ds["vdd"] < dd["vdd"]:
            shifter = "L2H"
        elif ds["vdd"] > dd["vdd"]:
            shifter = "H2L"
        else:
            shifter = "NONE"
        rules.append({"src": src, "dst": dst, "isolation": need_iso, "level_shifter": shifter})
    return {"breakeven_ms": breakeven_ms, "crossing_rules": rules}
```

对含 0.90 V 可关断大核域 `CPU_BIG`（净省漏电 40.0 mW，唤醒耗能 64.0 $\mu\text{J}$）、0.50 V 近阈值域 `NPU_NTC`（净省漏电 17.2 mW，唤醒耗能 34.4 $\mu\text{J}$）与 0.75 V 常开域 `AON_PMC` 的系统，`CPU_BIG` 与 `NPU_NTC` 的盈亏平衡空闲时间分别为 1.6 ms 与 2.0 ms。`CPU_BIG` 与 `NPU_NTC` 发往 `AON_PMC` 的信号须分别插入“ISO 加 `H2L`”与“ISO 加 `L2H`”；而常开域 `AON_PMC` 发往 `NPU_NTC` 的控制线因宿域活跃集合是源域子集，无需隔离单元，仅需 `H2L` 降压转换。

运行时常开域内的硬件“电源管理控制器”（Power Management Controller，简称 PMC）配合第 4.1 节操作系统空闲休眠状态（C-state）闭环运转。预计空闲短于盈亏平衡阈值时驻留浅休眠（C1 态，仅门控时钟）；超过阈值时冲刷私有脏缓存并由 PMC 按四步握手进入深度断电（C6 态：停局部时钟排空总线、拉起 ISO 钳位、发保存脉冲锁入 RFF、关断头开关），唤醒时严格按逆序分段合闸恢复。

## 光刻视场极限与芯粒化异构封装谱系

单芯片内部的低功耗技术即便推至极限，超大规模算力芯片继续扩张晶体管总数时，单一巨型裸片（Monolithic Die）仍会撞上三道物理与经济高墙。第一是深紫外（Deep Ultraviolet，简称 DUV）与极紫外（Extreme Ultraviolet，简称 EUV）步进光刻机单次曝光视场面积受限于约 $26\ \text{mm} \times 33\ \text{mm} = 858\ \text{mm}^2$；第二承接第 3.6.5 节晶圆良率规律，逼近 $800\ \text{mm}^2$ 的大裸片遇单点致命缺陷即整片报废，良率常跌至二三成；第三是先进节点“工艺微缩分化”，在 3 nm 与 5 nm 制程下数字逻辑仍享高密度红利，但高速串行解串器（Serializer/Deserializer，简称 SerDes）与模拟输入输出（Input/Output，简称 I/O）受无源阻抗器件与高摆幅耐压管限制几乎难以微缩，大容量 SRAM 微缩率亦显著放缓，全绑定在 3 nm 大裸片上会造成高昂晶圆浪费。

现代高端芯片由此转向“芯粒”（Chiplet，把巨型系统拆分为多颗独立制造、经先进封装高速互连重构为单一逻辑系统的模块化裸片）路线，大裸片与多芯粒切分的缺陷容错与良率曲线对比如下图所示。

![单颗巨型裸片逼近光刻掩膜视场上限遭遇良率陡降与切分为多颗小芯粒隔离晶圆缺陷的良率对比。](fig/reticle_chiplet_yield.svg){width=92%}

将 $800\ \text{mm}^2$ 以上的系统切分为多颗 $150\ \text{mm}^2$ 至 $200\ \text{mm}^2$ 的小芯粒后，晶圆随机缺陷被隔离在受污单粒内，单粒良率维持在七成以上高位；同时可实施“异构工艺解耦”，仅把核心数字计算芯粒留在 3 nm 或 4 nm 尖端节点，将内存控制器、SerDes I/O 芯粒与大容量末级缓存剥离至成熟经济的 6 nm 至 12 nm 节点独立流片。从印制电路板（Printed Circuit Board，简称 PCB）迈向二维（2D）、二维半（2.5D）与三维（3D）先进封装，本质是持续压缩焊盘间距与寄生电容的物理演进，各层级参数对比如下表所示。

| 互连与封装集成层级 | 典型物理工艺载体 | 焊球或键合间距量级 | 面互连密度（$\text{mm}^{-2}$） | 单比特传输能耗（$\text{pJ/bit}$） | 代表性系统集成形态 |
|---|---|---|---|---|---|
| 板级跨封装互连 | PCB 差分走线配长距 SerDes | $400 \sim 1000\ \mu\text{m}$ | $1 \sim 6$ | $5.0 \sim 10.0$ | 双路服务器跨插槽处理器或板卡间通信 |
| 2D 有机基板多芯粒 | 高密度有机封装基板（标准封装） | $110 \sim 130\ \mu\text{m}$ | $60 \sim 85$ | $0.50 \sim 1.0$ | 多颗计算芯粒围绕中央 I/O 芯粒并排拼装 |
| 2.5D 硅中介层与硅桥 | 无源硅中介层（CoWoS）或局部硅桥（EMIB） | $25 \sim 55\ \mu\text{m}$ | $330 \sim 1600$ | $0.25 \sim 0.50$ | 计算大芯粒与多颗高带宽内存（HBM）紧耦合 |
| 3D 微凸块垂直堆叠 | 减薄硅片硅通孔（TSV）配焊料微凸块 | $20 \sim 40\ \mu\text{m}$ | $600 \sim 2500$ | $0.15 \sim 0.35$ | HBM 内部多层 DRAM 颗粒垂直叠封 |
| 3D 无凸块混合键合 | 铜对铜混合键合（Cu-Cu Hybrid Bonding） | $3 \sim 9\ \mu\text{m}$ | $1.2 \times 10^4 \sim 10^5$ | $0.02 \sim 0.05$ | 计算芯粒垂直堆叠大容量三维缓存 |

三类主流封装剖面如下图所示。2D 封装将多颗芯粒经百微米凸块并排贴装在有机基板上，受有机介质激光盲孔与铜线宽限制，单位裸片边缘海岸线（Beachfront）的通道密度较低。

![二维有机基板、二点五维硅中介层与三维无凸块铜对铜混合键合先进封装剖面对比。](fig/packaging_2d_25d_3d.svg){width=92%}

横向 2.5D 集成中，台积电“晶圆基底芯片封装”（Chip-on-Wafer-on-Substrate，简称 CoWoS）利用整块无源单晶硅制作“硅中介层”（Silicon Interposer），借晶圆级大马士革铜互连工艺在其表面光刻亚微米级金属“重布线层”（Redistribution Layer，简称 RDL），将计算芯粒与高带宽内存（High Bandwidth Memory，简称 HBM，衔接第 3.4 节）经数十微米微凸块并排倒装焊在中介层上，铺设千位宽超宽并行总线；英特尔“嵌入式多裸片互连桥”（Embedded Multi-die Interconnect Bridge，简称 EMIB）则仅在相邻芯粒交界处的有机基板凹腔内嵌入小块高密硅桥，兼顾局部高密互连与超大封装尺寸良率。

纵向 3D 堆叠依靠减薄硅片内填充铜导体的“硅通孔”（Through-Silicon Via，简称 TSV）打通垂直供电与信号走廊。早期焊料微凸块受回流焊熔融挤出桥连限制难破 $20\ \mu\text{m}$ 间距；最新三维缓存堆叠已迈入无凸块“铜对铜混合键合”（Cu-Cu Hybrid Bonding）。制造中借化学机械抛光将晶圆表面研磨至亚纳米平整度，并使嵌入式微米铜盘表面略低于周围二氧化硅电介质面数纳米，先在室温下令洁净电介质面依靠分子间作用力瞬时贴合密封，再经约 150 ℃ 至 300 ℃ 低温退火促使凹陷铜盘因热膨胀系数高于二氧化硅而向上延展接触、完成固态铜原子扩散融合。混合键合彻底消除焊球寄生电容，间距压至 $9\ \mu\text{m}$ 至 $3\ \mu\text{m}$ 以下，面密度逾万至十万根每平方毫米，单比特能耗仅约 0.04 pJ/bit，跨片访存延迟与能效逼近同片金属层。

## 开放裸片互连协议栈与三维热良率协同

为打破早期芯粒仅限单一厂商私有接口互联的封闭局面，产业界联合制定了开放标准“通用芯粒高速互连”（Universal Chiplet Interconnect Express，简称 UCIe）[^366-sharma-2022]，以三层解耦协议栈支撑跨代工厂、跨知识产权（Intellectual Property，简称 IP）供应商的异构集成，如下图所示。

![异构工艺节点芯粒解耦集成拓扑与开放裸片间互连标准三层协议栈及良率自愈机制。](fig/ucie_hetero_stack.svg){width=92%}

[^366-sharma-2022]: 开放裸片互连标准 UCIe 的三层规范与三维混合键合技术，参见 UCIe 联盟《Universal Chiplet Interconnect Express (UCIe) Specification》及 Debendra Das Sharma 等发表于《IEEE Micro》（2022 年）的《Universal Chiplet Interconnect Express (UCIe), An Open Industry Standard for Innovations with Chiplets at Package Level》。

UCIe 最底层“物理层”（Physical Layer，简称 PHY）摒弃高功耗模拟锁相 SerDes，改用低摆幅单端源同步时钟转发并行收发器（同时定义 16 通道一组的 2D 标准封装模块与 64 通道一组的 2.5D 先进封装模块），并预留备用引脚支持硬件级“冗余车道修复”（Lane Repair）在线替换断路微凸块。中间“裸片间适配器层”（Die-to-Die Adapter）负责链路训练协商、低功耗握手、循环冗余校验（Cyclic Redundancy Check，简称 CRC）及微秒级硬件微片重传（Flit Retry），把残余未检出误码率压至 $10^{-27}$ 以下。顶层“协议层”（Protocol Layer）将微片流原生映射为外设组件高速互连（Peripheral Component Interconnect Express，简称 PCIe）、支持跨芯粒硬件缓存一致性与内存池共享的计算快速链接（Compute Express Link，简称 CXL，衔接第 3.5.3 节）或定制低延迟流式协议。

把多颗芯粒推向三维紧耦合封装还必须前置化解两项系统工程约束。第一项是三维热流叠加与垂直串联热阻瓶颈。3D 叠层功率在同一水平面积累加，主散热通道位于顶部“集成散热盖”（Integrated Heat Spreader，简称 IHS）与导热界面材料（Thermal Interface Material，简称 TIM）。底层热量须穿过低导热率的层间键合电介质与上层减薄硅片才能排向散热器。若将百瓦级高热流计算芯粒压在底层，巨量热流穿过层间热阻将引发显著附加温升与局部过热降频；反之将高发热计算芯粒置于顶层直贴散热盖、低功耗缓存芯粒置于下层，即可大幅削减峰值结温。下面的 `evaluate_3d_chiplet_stack` 函数定量核算了键合面密度、互连总功耗与自底向上叠层稳态结温分布。

```python
def evaluate_3d_chiplet_stack(pitch_um, e_bit_pj, bw_tbps, layers_bottom_to_top,
                              r_sink_kw=0.18, t_amb_c=35.0):
    """核算三维键合面密度、互连总功耗以及自底向上叠层稳态结温分布。"""
    bumps_per_mm2 = round(1e6 / (pitch_um ** 2), 1)
    link_power_w = round(bw_tbps * 1000.0 * e_bit_pj * 1e-3, 2)
    n = len(layers_bottom_to_top)
    total_p = sum(layer["power_w"] for layer in layers_bottom_to_top)
    temps = [0.0] * n
    temps[n - 1] = t_amb_c + r_sink_kw * total_p
    for k in range(n - 2, -1, -1):
        upward_heat_w = sum(layers_bottom_to_top[i]["power_w"] for i in range(k + 1))
        temps[k] = temps[k + 1] + layers_bottom_to_top[k]["r_to_upper_kw"] * upward_heat_w
    named_temps = {layers_bottom_to_top[i]["name"]: round(temps[i], 2) for i in range(n)}
    return {
        "bumps_per_mm2": bumps_per_mm2,
        "link_power_w": link_power_w,
        "temps_c": named_temps,
        "peak_temp_c": round(max(temps), 2),
    }
```

从 $45.0\ \mu\text{m}$ 间距微凸块（0.35 pJ/bit）升级为 $9.0\ \mu\text{m}$ 铜对铜混合键合（0.04 pJ/bit）后，互连面密度由 $493.8\ \text{mm}^{-2}$ 提升 25 倍至 $12345.7\ \text{mm}^{-2}$，8.0 Tbps 跨层带宽功耗由 2.80 W 降至 0.32 W。面对 110.0 W 计算裸片与 15.0 W 缓存裸片（环境 35.0 ℃，顶部散热器热阻 0.18 K/W），若计算裸片置底（层间热阻 0.16 K/W），底层热量穿过界面叠加 17.6 ℃ 温升，令峰值结温高达 75.1 ℃；改将 110.0 W 计算裸片置顶直贴散热盖并配混合键合薄界面（热阻 0.10 K/W）后，计算核结温降至 57.5 ℃，全栈峰值结温仅 59.0 ℃，削减 16.1 ℃ 峰值温升。

第二项约束是不可逆合封下的“已知良好裸片”（Known Good Die，简称 KGD，入封前经全速测试确认无缺陷的裸片）筛选与复合良率控制。先进封装一旦合封十余颗芯粒与 HBM 便无法无损拆修，设贴装良率为 $Y_{\text{asm}}$、入封 $k$ 颗芯粒各自纯度为 $Y_{\text{KGD},i}$，整包良率服从连乘衰减律 $Y_{\text{pkg}} = Y_{\text{asm}} \prod_{i=1}^{k} Y_{\text{KGD},i}$（10 颗 98% 纯度芯粒合封单因漏检坏片即损失近 19% 成品模组）。因微凸块与混合键合铜盘极细、探针直扎易伤键合面，可测性设计（Design for Testability，简称 DFT）须在切晶前借牺牲焊盘运行全速逻辑与存储器内建自测试（Logic/Memory Built-In Self-Test，简称 LBIST/MBIST）筛除坏片，并在叠层内部署 IEEE 1838 三维测试端口扫描通断，结合冗余计算核屏蔽与 UCIe 车道修复兑现良率优势。

至此，第 3 章从布尔开关门、流水线微结构、多级存储与互连、物理版图收敛，直至低功耗异构 SoC 与三维芯粒集成的硬件体系已完整闭合。本节确立的大小核非对称能效、DVFS 调压时序、多电源域断电盈亏平衡阈值及 CXL 与 UCIe 多芯粒拓扑，直接构成了第 4 章操作系统能量感知调度、设备电源管理与非一致内存访问（Non-Uniform Memory Access，简称 NUMA）分配的底层契约，并为第 5 章与第 8 章大规模智能算力集群奠定了物理基石。

## 参考来源

| 来源类型 | 文献或行业标准名称 | 核心涉及内容 |
|---|---|---|
| 学术会议与教材 | Mark Horowitz, *Computing's Energy Problem (and what we can do about it)*, ISSCC, 2014；以及 John L. Hennessy, David A. Patterson, *Computer Architecture: A Quantitative Approach* (6th Ed.), Morgan Kaufmann, 2017 | 纳米 CMOS 工艺指令控制、缓存访问与算术运算的皮焦级能量分解账本，以及领域专用加速器摊销控制开销的定量能效理论 |
| 学术期刊综述 | Ronald G. Dreslinski, Michael Wieckowski, David Blaauw, Dennis Sylvester, Trevor Mudge, *Near-Threshold Computing: Reclaiming Moore's Law Through Energy Efficient Integrated Circuits*, Proceedings of the IEEE, 2010 | 近阈值计算最低每操作能量点（MEP）U 形曲线成因、随机掺杂涨落延迟敏感性以及 8T 读写分离与读写辅助低电压 SRAM 电路 |
| 工程专著与标准 | David Flynn, Rob Aitken, Alan Gibbons, Kaijian Shi, *Low Power Methodology Manual: For System-on-Chip Design*, Springer, 2007；以及 *IEEE Std 1801 Unified Power Format (UPF)* | 高阈值头尾开关管电源门控、涌浪电流菊花链控制、隔离单元、电平转换器、状态保持触发器及 UPF 电源状态表自动化签核 |
| 集成电路教材 | Neil H. E. Weste, David Money Harris, *CMOS VLSI Design: A Circuits and Systems Perspective* (4th Ed.), Addison-Wesley, 2010 | 数字 CMOS 动态翻转、静态亚阈值与栅氧漏电物理方程、6T SRAM 蝴蝶曲线静态噪声容限（SNM）以及 DVFS 软硬件调频调压时序 |
| 行业规范与专著 | Debendra Das Sharma et al., *Universal Chiplet Interconnect Express (UCIe): An Open Industry Standard for Innovations with Chiplets at Package Level*, IEEE Micro, 2022；以及 John H. Lau, *Semiconductor Advanced Packaging*, Springer, 2021 | 光刻掩膜视场极限与芯粒良率建模、2.5D CoWoS 硅中介层、3D TSV 与无凸块铜对铜混合键合、UCIe 三层协议栈、三维叠层热阻与 KGD 测试 |
