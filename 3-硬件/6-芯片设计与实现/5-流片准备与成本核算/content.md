# 流片准备与成本核算

当后端物理设计走完布局布线且全角静态时序裕量全部转正（第 3.6.4 节）后，研发团队便站到了芯片工程代价最不可逆的门槛前，即流片（tape-out，源于早期将各层光刻几何多边形写入磁带并移交掩膜车间刻写光刻版的工业称谓）。现代互补金属氧化物半导体（complementary metal-oxide-semiconductor，简称 CMOS）工艺需经历 40 至 80 余道光刻与刻蚀工序，先进节点全套电子束光刻掩膜版与工程启动费用动辄耗资上千万美元。一旦版图送厂启动制版，哪怕底层多晶硅残留一处微小线距违例、后期手工网表补丁引入一处布尔逻辑偏差，或是片内百万颗深埋触发器缺乏从外部探针台定位随机尘埃缺陷的测试通路，都会招致数月工期延误与巨额重新制版（re-spin）损失。与此同时，硅片走出洁净室后能否在商业系统中立足，还取决于圆形晶圆的边缘切割损耗、随机缺陷引起的良率面积衰减、片上静态随机存取存储器（static random-access memory，简称 SRAM）主导的面积膨胀，以及剔除宣传水分后的单工作点性能能效比。跨越物理规则零违例签核、可测试性设计（design for testability，简称 DFT）与晶圆缺陷良率经济账这三道生死关，构成了芯片从物理版图走向规模量产的工程闭环。

## 物理、拓扑与电学零违例签核

交付晶圆代工厂制版的物理载体是记录各层光刻多边形顶点坐标的二进制版图数据库。成熟工艺普遍采用图形数据系统版图格式（graphic data system II，简称 GDSII），而百亿晶体管级先进芯片为避免单文件膨胀至数百吉字节，广泛转向支持分层阵列复用与变长整数压缩的开放艺术系统交换标准（open artwork system interchange standard，简称 OASIS），将版图体积缩减十倍以上。在导出终版 GDSII 或 OASIS 文件前，版图必须通过独立验证引擎（如商业工具 Siemens Calibre、Synopsys Formality，或开源生态中的 Magic 与 KLayout）执行的签核（signoff，即放行制版前所有物理、逻辑与电学硬性违例必须严格清零的终审程序）。下表汇总了流片前四大签核关卡的比对基准、失效隐患与修复手段。

| 签核关卡类别 | 核验输入与比对基准 | 重点拦截的制造或电路失效隐患 | 典型后端工程修复手段 |
|---|---|---|---|
| 设计规则检查（DRC） | 版图多边形对比晶圆厂光刻工艺规则集 | 线距短路、通孔包边不足、刻蚀天线电荷击穿栅氧、抛光碟形凹陷 | 拆线重布、跨高层跳线或插反偏保护二极管、自动填充冗余金属块 |
| 版图与原理图一致性（LVS） | 版图提取的器件连通图对比签核门级网表 | 电源地或信号意外短接、开路漏连、引脚错接及晶体管宽长比失配 | 定位几何短接坐标或开路缺口，修正互连多边形与阱接触直至图同构 |
| 逻辑形式等价性（LEC） | 经时序修补与插扫描链的终版网表对比黄金 RTL | 后期手工网表补丁、扫描链穿线或驱动档位替换意外篡改布尔功能 | 用布尔可满足性求解器生成反例，定位不等价组合逻辑锥并修正 |
| 电学规则与压降电迁移（ERC / IR / EM） | 含三维寄生阻容的供电信号网表配合翻转波形 | 悬空栅漏电、多驱动争用、寄生可控硅闩锁、瞬态压降与电迁移断路 | 补齐阱接触与高低电平绑定单元，加密电源网格条带与去耦电容 |

![物理设计版图与黄金网表依次通过设计规则检查、版图原理图一致性与形式等价证明以及电学可靠性检查后放行掩膜制版的签核流程。](fig/physical_signoff.svg){width=92%}

如上图所示，第一道防线是设计规则检查（design rule check，简称 DRC），逐层核验多边形几何尺寸是否落在代工厂光刻显影与刻蚀工艺窗口之内。除直观的最小线宽、最小线距、金属端头延伸与通孔包边余量外，DRC 必须重点根治两项直接决定晶圆良率的后道制造效应。其一是等离子体干法刻蚀期间的天线效应（antenna effect，即裸露长金属互连线在刻蚀腔体内像天线一样收集游离等离子体电荷并击穿薄栅极氧化层的物理现象）。现代纳米级金属氧化物半导体场效应晶体管（metal-oxide-semiconductor field-effect transistor，简称 MOSFET）的栅极绝缘层厚度仅约 1 nm，若某中间层长铜线已通过下层通孔接在晶体管栅极上，而上游驱动管的源漏低阻泄放通路尚待更高层金属制作完毕才能连通，刻蚀等离子体注入金属侧壁的静电荷便无处释放而全部积聚在栅氧两端。一旦裸露金属面积与所连栅氧面积之比（天线比）超出工艺安全上限，高场隧穿电流就会造成栅氧永久击穿或潜在早衰漏电。后端修复有两种标准手段：一是在靠近栅极处截断底层长线，打通孔跳上最后才刻蚀的最高层金属短桥（金属跳线 metal jumper），使长导线在自身刻蚀期间与脆弱栅极物理断开；二是在栅极旁就近并联一颗平时处于反偏截止状态的天线保护二极管（tie-down diode），借助刻蚀腔内强紫外辐射与高温激发的反向漏电流将静电荷安全导入硅衬底。

DRC 治理的第二项后道隐患来自化学机械抛光（chemical mechanical planarization，简称 CMP，即每一层铜互连电镀完成后用化学浆料与旋转抛光垫将晶圆表面磨平，以供下一层超浅焦深光刻机精准对焦的平坦化工序）。由于电镀铜比周围二氧化硅或低介电常数绝缘介质更软，若版图局部布满密集宽铜线而相邻区域大片留白，抛光垫在软硬交界处的研磨速率差异便会导致铜线区出现碟形凹陷（dishing）或介质侵蚀塌陷，引发上层光刻失焦与互连断路。故流片前须在全片各层空白区自动填入不接任何电信号的悬浮冗余金属填充块（dummy metal fill），将任意百微米滑动窗口内的局部金属面积密度严格约束在均匀窗口（典型为 20% 至 80%）内；由于悬浮金属块会与相邻信号线产生额外边缘耦合电容，完成填充后必须重新提取三维寄生阻容网络并复核静态时序。

第二道防线协同锁定几何版图、物理门级网表与前端黄金寄存器传输级（register-transfer level，简称 RTL）代码三者严丝合缝。版图与原理图一致性检查（layout versus schematic，简称 LVS）从版图有源区与栅极多晶硅的交叠多边形反向识别每颗物理晶体管的沟道宽长比及源漏栅极，顺着数十亿个接触孔与通孔还原物理电路拓扑，并调用图同构算法与签核门级网表逐节点核对，拦截任何几何短接、开路漏连与器件参数失配。流片冲刺阶段，工程师常为收敛最后几条违例路径或修补边界功能缺陷而下达工程变更单（engineering change order，简称 ECO，即调用预先均匀散布在版图中的备用空闲逻辑门 spare cells，仅改动顶层少量金属连线完成局部逻辑替换的微创补丁技术）。为防止手工 ECO 补丁、缓冲器替换或扫描链重排意外篡改算术与控制功能，逻辑形式等价性检查（logical equivalence checking，简称 LEC）以全片寄存器输出和芯片主输入端口为切分点，将全片拆解为数十万个独立的纯组合逻辑锥，调用二叉决策图与布尔可满足性求解器在数学上穷尽证明修补后的终版网表与黄金 RTL 在全部输入组合下百分之百布尔等价，彻底消除传统门级动态仿真因向量覆盖不全而漏放篡改缺陷的风险。

第三道防线涵盖电学规则检查（electrical rule check，简称 ERC）与供电可靠性终审。ERC 负责清查高阻悬空输入栅极、多驱动器输出争用短接，并严格校验衬底接触与 N 阱接触单元（well tap）的最大几何间距，防止大电流瞬态扰动触发 CMOS 衬底内寄生的双极型可控硅正反馈回路而烧毁芯片，即闩锁效应（latch-up）。随后，电源完整性签核工具结合高翻转率激励波形，按皮秒步长校核供电网格的最恶劣瞬态动态电压降（dynamic IR drop，通常要求压降幅度不超过标称电压的 5% 至 10%，以免局部逻辑门延迟激增导致建立时间崩溃），并核算高电流密度电源条带、信号线与通孔在十年持续运行寿命内的交直流电迁移（electromigration，简称 EM，即高速电子动量持续撞击金属原子发生定向迁移、最终拉出空洞断路或挤出晶须短路的物理老化效应）安全裕度。

## 扫描链移位、故障敏化与存储器自修复

清零全部签核违例仅证明“送厂母版无设计错误”，却无法阻止晶圆制造中随机飘落的亚微米尘埃或电镀空洞毁掉单颗物理裸片。流片前的功能验证（第 3.6.3 节）旨在检验一份 RTL 设计是否存在逻辑错误；晶圆下线后的制造测试则是在自动测试设备（automated test equipment，简称 ATE，含晶圆探针台与成品测试机）上，以每颗数秒的机台时间预算从成千上万颗物理裸片中逐颗筛出制造坏片。现代芯片内埋数百万颗触发器（状态空间达 $2^{10^6}$ 量级），外部却仅有百余根引脚；若无专用内部测试结构，机台既无法将深层触发器驱动至目标初态（缺乏可控性），也无法将深层节点故障传出引脚（缺乏可观测性），故量产芯片必须植入可测试性设计电路[^365-bushnell-2000]。

[^365-bushnell-2000]: 数字集成电路粘连与跳变延迟故障建模、扫描链移位架构、自动测试图形生成敏化算法及存储器行进测试的完整理论，参见 Michael L. Bushnell 与 Vishwani D. Agrawal 合著《Essentials of Electronic Testing for Digital, Memory and Mixed-Signal VLSI Circuits》，Springer 2000 年出版。

![将普通边沿触发器替换为前端集成二选一多路器的扫描触发器并首尾串接成直通芯片测试引脚的移位扫描链电路结构。](fig/scan_chain_dft.svg){width=92%}

针对数字逻辑，标准方案是如上图所示的全扫描链架构。综合工具将全片普通边沿 D 触发器替换为前端内嵌二选一多路选择器（multiplexer，简称 MUX）的扫描触发器（scan D flip-flop，简称 SDFF），由全局扫描使能信号（scan enable，简称 SE）统一切换：正常运行时令 SE 为 0，多路器选通组合逻辑功能输出 D；测试移位时令 SE 为 1，多路器切入扫描输入 SI，后端按物理邻近顺序将前级 SDFF 输出 Q 连入后级 SI，把全片百万颗触发器串联成直通外部扫描输入引脚 SI 与扫描输出引脚 SO 的大型移位寄存器链，即扫描链（scan chain）。

扫描链把深层时序测试直接降维为纯组合逻辑测试。工业界将物理短路与开路统一抽象为节点电平被永久钳位在 0 或 1 的固定型粘连故障（stuck-at fault，分粘连零 SA0 与粘连一 SA1），以及门延迟恶化的跳变延迟故障。自动测试图形生成（automatic test pattern generation，简称 ATPG，即在组合网表上反向搜索能激活内部故障并将差异传至可观测触发器的紧凑测试向量集算法）原理如下图所示。

![组合逻辑锥中粘连零故障的反相激励激活与或门非控制值敏化传播路径，以及扫描链串行移入、单拍或双拍捕获与流水移出的三步节拍。](fig/atpg_sensitization.svg){width=92%}

如上图左栏所示，为检出与门输出节点的 SA0 故障，ATPG 须令上游输入 q0 与 q1 同取 1 以在无故障时激活反相电平 1，同时将下游或门旁路输入 q2 设为非控制值 0（若设为控制值 1 则或门输出恒为 1，故障被屏蔽），从而将“正常 1、故障 0”差异敏化传播至捕获端 d0。在 ATE 机台上，测试按右栏三步节拍运行：第一步令 SE 为 1 打入 $N_{\text{ff}}$ 拍慢速移位时钟，串行移入测试向量实现完全可控；第二步令 SE 为 0，打 1 拍功能时钟捕获粘连故障响应（若连打两拍全速脉冲则可筛查慢速延迟缺陷，称实速测试 at-speed test）；第三步令 SE 为 1 打 $N_{\text{ff}}$ 拍移位时钟，移出状态至 SO 比对并重叠移入下一向量。因移位期全片触发器并发翻转率高达约 50%（功能模式仅 10% 至 15%），工程上常将长链拆为数百条短链配片上解压缩电路，并降低移位主频以防瞬态压降误伤良片。下面的 `simulate_scan_atpg` 函数核算了流水移位周期与故障覆盖率。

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

以包含 3 颗内部触发器（q0、q1、q2），并由与门（`n_and = q0 & q1`）、或门（`d0 = n_and | q2`）、异或门（`d1 = q1 ^ q2`）及反相器（`d2 = 1 - q0`）构成的三级时序子电路为例，电路内部 7 条信号节点共存在 14 处潜在 SA0 与 SA1 粘连故障。将 3 颗触发器串成 $N_{\text{ff}} = 3$ 级扫描链后，仅需 $(1, 1, 0)$、$(1, 0, 0)$、$(0, 1, 1)$ 与 $(0, 0, 0)$ 共 4 组紧凑 ATPG 向量即可覆盖全集：例如首组向量 $(1, 1, 0)$ 令与门输出置 1 且或门旁路 q2 置 0，一举检出 q0、q1、与门输出及 d0 的粘连零故障；次组向量 $(1, 0, 0)$ 令与门输出翻转为 0，检出与门输出与 d0 的粘连一故障。在移出与下一向量移入重叠的流水节拍下，首向量移入耗 3 拍，每组向量捕获 1 拍加移出 3 拍，累计仅耗用 $3 + 4 \times (1 + 3) = 19$ 拍机台时钟，即可百分之百检出全部 14 处内部粘连故障（工业量产数字芯片通常要求固定型粘连故障覆盖率达到 99% 以上）。

![片上存储器内建自测试控制器按行进序列全速遍历静态随机存取存储器阵列，并烧写电子熔丝启用备用冗余行列替换坏位的自修复架构。](fig/mbist_repair.svg){width=92%}

针对无法拆插扫描触发器的高密度定制 SRAM 硬宏，片内专门集成如上图所示的存储器内建自测试（memory built-in self-test，简称 MBIST，即集成在硅片内部、测试态下按芯片全速时钟自主生成读写地址与背景数据图形并就地比对响应的专用硬件状态机）。MBIST 状态机除了能写入相邻比特呈“0101”与“1010”交替分布的棋盘格图形（checkerboard pattern）以排查物理邻位桥接短路外，工业量产最常运行复杂度为 $10N$（$N$ 为存储单元地址总数）的 March C- 行进测试序列：状态机先向全阵列顺序写 0 初始化，随后按地址升序逐单元执行“读 0 校验并立即改写 1”、再按升序执行“读 1 校验并立即改写 0”，接着倒转方向按地址降序逐单元执行“读 0 并写 1”、降序“读 1 并写 0”，最后全阵列遍历复读 0。这一正反双向行进读写过程能完备捕获单比特粘连、行译码器错指以及位线耦合串扰缺陷。当晶圆探针台上的 MBIST 比较器捕获到零星尘埃坏位坐标后，机台当场通过高压脉冲烧写片上非易失电子熔丝（electronic fuse，简称 eFuse）固化失效地址；此后每次芯片上电启动时，内置修复译码器自动读取熔丝映射表，将发往损坏行或列的访问在硬件层透明重定向至阵列边缘预留的备用冗余行与冗余列（详见第 9.1.8 节），将原本因个别坏比特就得整颗报废的大芯片修复为完好良片，常能把大缓存处理器的整片晶圆良率拉升十余个百分点。

## 晶圆切割几何、负二项良率与掩膜摊销经济学

版图交付制版后，单颗量产芯片综合总成本 $C_{\text{unit}}$ 由按总出货量 $N_{\text{vol}}$ 均摊的一次性工程费用（non-recurring engineering，简称 NRE，含全套光刻掩膜制版、电子设计自动化工具授权及接口硬核买断费）与单颗可变生产成本（完好裸片硅成本 $C_{\text{good\_die}}$、封装费 $C_{\text{pkg}}$ 及机台测试费 $C_{\text{test}}$）叠加决定。

$$C_{\text{unit}}(N_{\text{vol}}) = \frac{C_{\text{NRE}}}{N_{\text{vol}}} + C_{\text{good\_die}} + C_{\text{pkg}} + C_{\text{test}}$$

步进扫描光刻机单次曝光的最大矩形视场称为曝光场极限（reticle limit，标准尺寸约 $26\ \text{mm} \times 33\ \text{mm} = 858\ \text{mm}^2$）。130 nm 成熟节点全套掩膜约十万美元，28 nm 升至百余万美元，而动用极紫外光刻（extreme ultraviolet lithography，简称 EUV）的 5 nm 与 3 nm 节点全掩膜及启动费高达 1500 万至 3000 万美元以上。仅需数十颗样片的科研与原型团队常借助多项目晶圆（multi-project wafer，简称 MPW，即把数十个独立小设计拼入同一公共曝光场按面积分摊掩膜费的班车拼车流片），以数万美元低门槛获取样片；定型量产跨过产量平衡点后，再转为独占曝光场的专用全掩膜流片。

在专用全掩膜量产下，单颗完好裸片硅成本 $C_{\text{good\_die}}$ 取决于直径 $d = 300\ \text{mm}$ 圆形硅晶圆加工总价 $C_{\text{wafer}}$ 与每片产出的合格良片数，分两步定量推导[^365-hennessy-2017]。

[^365-hennessy-2017]: 300 mm 圆形晶圆切割矩形裸片边缘损耗公式、泊松与负二项式聚类良率模型及面积超线性成本定律，参见 John L. Hennessy 与 David A. Patterson 合著《Computer Architecture: A Quantitative Approach》（第 6 版）第 1 章，Morgan Kaufmann 2017 年出版。

![直径 300 mm 圆形晶圆扣除边缘禁区后的矩形裸片网格与随机缺陷分布，以及四档裸片面积下总切出数与负二项良率的双重衰减。](fig/wafer_dpw_yield.svg){width=92%}

第一步如上图左栏所示估算每片晶圆总裸片数（dies per wafer，简称 DPW）。扣除晶圆外圈机械夹持环形边缘禁区 $e_{\text{edge}} = 3.0\ \text{mm}$ 得有效直径 $d_{\text{eff}} = d - 2 e_{\text{edge}} = 294.0\ \text{mm}$；从有效圆面积除以单颗步进面积 $A$（含划片槽）的理想商中，扣除沿圆周 $\pi d_{\text{eff}}$ 被弧边截断的对角线几何投影损耗 $\sqrt{2A}$ 并向下取整，即得经典解析近似公式。

$$\text{DPW}(A) \approx \left\lfloor \frac{\pi (d_{\text{eff}} / 2)^2}{A} - \frac{\pi d_{\text{eff}}}{\sqrt{2 A}} \right\rfloor$$

第二步推导晶圆制造良率（wafer yield，记作 $Y$）。设单位面积平均致命缺陷数为缺陷密度 $D_0$（惯用单位 $\text{defects/cm}^2$，代入以 $\text{mm}^2$ 计的面积 $A$ 时须按 $1\ \text{cm}^2 = 100\ \text{mm}^2$ 换算为 $\text{cm}^2$）。若点缺陷在晶圆平面完全均匀独立洒落，单颗裸片零缺陷概率服从泊松良率公式 $Y_{\text{Poisson}}(A) = e^{-D_0 A}$；然而真实洁净室中的微粒与刻蚀瑕疵具有显著的空间团簇效应，多颗缺陷扎堆集中毁掉局部少数裸片，反而在客观上令其余晶圆区域比均匀假设更洁净。例如在 $D_0 = 0.10\ /\text{cm}^2$ 下，单颗 $600\ \text{mm}^2$（即 $6.0\ \text{cm}^2$）大裸片的泊松预测良率仅为 $e^{-0.60} = 54.88\%$，低估了实际产出；半导体工业界因此普遍采用引入聚类参数 $\alpha > 0$（现代逻辑产线经验值通常取 $\alpha \in [2, 5]$，$\alpha \to \infty$ 时极限退化为泊松公式，$\alpha = 1$ 时特化为强团簇玻色爱因斯坦公式）的负二项式良率模型（negative binomial yield model），在 $\alpha = 3.0$ 时给出更贴合产线实测的 $57.87\%$ 良率。

$$Y_{\text{NB}}(A) = \left(1 + \frac{D_0 A}{\alpha}\right)^{-\alpha}$$

每片晶圆有效完好裸片数（good dies per wafer，简称 GDPW）为 $\text{GDPW} = \text{DPW}(A) \cdot Y_{\text{NB}}(A)$，单颗完好裸片硅成本 $C_{\text{good\_die}} = C_{\text{wafer}} / \text{GDPW}$ 揭示了核心经济铁律：单颗良片硅成本随裸片面积超线性攀升。面积翻倍不仅令切出基数减半且废边占比上升，更令良率按负幂次加速下滑。下表列出 16,000 美元 300 mm 晶圆（$d_{\text{eff}} = 294\ \text{mm}$，$D_0 = 0.10\ /\text{cm}^2$，$\alpha = 3.0$）在四档面积下的账单：面积从 $75.0\ \text{mm}^2$ 放大 8 倍至 $600.0\ \text{mm}^2$，单颗硅成本从 20.78 美元跃升至 321.49 美元，增幅高达 15.47 倍。

| 单颗裸片面积 $A$ | 晶圆总切出数 DPW | 负二项式良率 $Y_{\text{NB}}$ | 每晶圆完好裸片数 GDPW | 单颗完好裸片硅成本 | 每平方毫米有效硅单价 |
|---|---|---|---|---|---|
| 75.0 mm²（中型系统芯片） | 829 颗 | 92.86% | 769.81 颗 | 20.78 美元 | 0.277 美元/mm² |
| 162.0 mm²（中型计算芯粒） | 367 颗 | 85.40% | 313.43 颗 | 51.05 美元 | 0.315 美元/mm² |
| 300.0 mm²（大型图形处理器） | 188 颗 | 75.13% | 141.25 颗 | 113.28 美元 | 0.378 美元/mm² |
| 600.0 mm²（巨型单芯片） | 86 颗 | 57.87% | 49.77 颗 | 321.49 美元 | 0.536 美元/mm² |

下图并列展示了掩膜 NRE 随产量摊销拐点与巨型单芯片拆分为多颗小芯粒（chiplet，即把巨型单芯片切分为多颗高良率小型裸片分别流片筛检，再经高密度封装基板互连重构完整系统的模块化架构）的面积成本拐点。

![多项目晶圆拼车流片与专用全掩膜量产在 8013 颗出货量处的成本摊销拐点，以及 600 mm² 单芯片拆分为四颗 162 mm² 芯粒后的单颗成本下降。](fig/nre_chiplet_cost.svg){width=92%}

如上图左栏所示，若某芯片采用 MPW 拼车流片的分摊启动费为 35,000 美元、增购样片单颗报价 420 美元，而转为专用全掩膜量产的 NRE 高达 3,200,000 美元、量产单颗可变成本降至 25 美元，下面的 `compute_nre_breakeven` 函数即可直接算出从拼车原型切向全掩膜量产的出货量拐点。

```python
def compute_nre_breakeven(mpw_nre_usd, mpw_unit_usd, mask_nre_usd, mask_unit_usd):
    """核算多项目晶圆拼车（MPW）与专用全掩膜（Full-Mask）量产流片的盈亏平衡出货量。"""
    breakeven_vol = math.ceil((mask_nre_usd - mpw_nre_usd) / (mpw_unit_usd - mask_unit_usd))
    return {"breakeven_volume": breakeven_vol,
            "unit_at_1k_mask_usd": round(mask_nre_usd / 1000 + mask_unit_usd, 2),
            "unit_at_1m_mask_usd": round(mask_nre_usd / 1_000_000 + mask_unit_usd, 2)}
```

令两套流片方案的总支出相等，求得盈亏平衡出货量为 $\lceil (3200000 - 35000)/(420 - 25)\rceil = 8013$ 颗：若总需求仅 1,000 颗，盲目投产专用全掩膜会令每颗芯片背负 3,200 美元掩膜摊销，总单价高达 3,225.00 美元；而当终端出货放量至 1,000,000 颗时，单颗掩膜摊销稀释至 3.20 美元，总单价收敛至 28.20 美元。再看上图右栏的面积良率拐点，下面的 `evaluate_wafer_and_chiplet_cost` 函数定量核算了单颗巨型裸片拆分为四芯粒合封的制造成本收益。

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

把 $600.0\ \text{mm}^2$ 巨型单芯片拆为 4 颗同构芯粒并计入 8% 跨裸片互连面积开销后，单颗芯粒面积降至 $162.0\ \text{mm}^2$，良率由 57.87% 跃升至 85.40%，单颗良片仅 51.05 美元；加上 28.00 美元先进封装增量费后，四芯粒合封总成本为 $4 \times 51.05 + 28.00 = 232.20$ 美元，较巨型单芯片净省 27.77%，同时突破了 $858\ \text{mm}^2$ 单掩膜曝光极限。

## 裸片面积预算边界与片上存储主导效应

由于裸片面积经良率杠杆深刻支配制造成本，微架构冻结前必须精准预算硅片四大板块：标准单元数字逻辑区、片上 SRAM 硬宏区、模拟与高速物理层接口硬宏区（锁相环、内存接口物理层及串并转换器），以及四周提供电源注入、静电放电保护与封装键合的输入输出焊盘环（I/O pad ring）。

为剥离工艺微缩差异跨代横向度量逻辑复杂度，工程界统一以目标工艺库最小驱动二输入与非门（NAND2_X1，含 4 颗晶体管）面积 $A_{\text{NAND2\_X1}}$ 为基准，将纯标准单元面积 $A_{\text{std\_raw}}$ 折算为等效门数（gate equivalent，简称 GE，常以千门 kGE 计）$N_{\text{GE}} = A_{\text{std\_raw}} / A_{\text{NAND2\_X1}}$。由于单元若排满 100% 将无处安放时钟树缓冲器、保持延迟单元与绕线通道，预算时须除以布局利用率（placement utilization，记作 $\eta_{\text{util}}$，典型取 65% 至 80%），得实际逻辑占地 $A_{\text{std\_placed}} = A_{\text{std\_raw}} / \eta_{\text{util}}$。

容量 $C_{\text{bits}}$ 的片上 SRAM 硬宏除六晶体管位单元（6T bitcell）阵列外，还须集成行译码器、字线驱动、模拟差分灵敏放大器与冗余自修复外围（阵列占硬宏外框之比称存储宏面积效率 $\eta_{\text{sram}}$，典型为 65% 至 80%）。更关键的器件拐点在于，进入 7 nm 至 3 nm 世代后，数字逻辑门仍保持每代约 1.5 至 1.7 倍微缩，而 6T SRAM 位单元受低压读写静态噪声裕度与阈值涨落制约，微缩已严重趋缓（5 nm 至 3 nm 高密度位单元徘徊在 $0.021\ \mu\text{m}^2$ 附近）[^365-tsmc-sram]，导致现代处理器与加速器中片上 SRAM 硬宏常占核心区面积的 50% 至 70%。

[^365-tsmc-sram]: 先进鳍式场效应管与纳米片节点下数字逻辑与 6T SRAM 位单元微缩速率分叉的实测数据，参见台积电与三星发表于国际电子器件会议（IEDM）及国际固态电路会议（ISSCC）的 5 nm 与 3 nm 工艺技术论文。

外围键合焊盘间距 $p_{\text{pad}}$（典型 45 至 $60\ \mu\text{m}$）与环高 $h_{\text{pad}}$（120 至 $180\ \mu\text{m}$）受静电保护大管与机械键合限制几乎不随工艺微缩。四边排布 $N_{\text{pad}}$ 颗焊盘的方形裸片最终外框边长 $L_{\text{die}}$ 由焊盘周长需求与内部核心面积 $A_{\text{core}} = A_{\text{std\_placed}} + A_{\text{sram}} + A_{\text{phy}}$ 需求的较大者锁定。

$$L_{\text{die}} = \max\left( \left\lceil \frac{N_{\text{pad}}}{4} \right\rceil \cdot p_{\text{pad}},\ \sqrt{A_{\text{std\_placed}} + A_{\text{sram}} + A_{\text{phy}}} \right) + 2 h_{\text{pad}}$$

![外围焊盘周长撑大裸片造成内部留白的焊盘受限微控制器与高密度核心撑大边长的核心受限智能加速器对比，以及核心区内片上存储过半的面积占比。](fig/die_area_budget.svg){width=92%}

如上图所示，当焊盘周长大于核心边长时，芯片呈焊盘受限（pad-limited）形态，内部留下空白硅面积浪费（可改用面阵倒装封装或高速串行接口化解）；反之则呈核心受限（core-limited）形态。下面的 `budget_die_area` 函数完成了两类典型芯片的面积预算与边界判定。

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

下表对比了 144 引脚微控制器（microcontroller unit，简称 MCU）与集成 32 MiB 片上缓存的智能张量加速器（neural processing unit，简称 NPU）预算账单：微控制器受四周引脚周长制约落入焊盘受限（$5.198\ \text{mm}^2$），而张量加速器落入核心受限（$26.936\ \text{mm}^2$），其中 SRAM 硬宏占核心区高达 59.25%。

| 面积预算分项指标 | 多引脚微控制器（MCU） | 智能张量加速器（AI NPU） | 物理核算口径说明 |
|---|---|---|---|
| 逻辑规模与基准与非门面积 | 120 kGE（0.80 um² 节点） | 25,000 kGE（0.20 um² 节点） | 纯单元面积分别为 0.096 mm² 与 5.000 mm² |
| 布局后逻辑面积（利用率 72%） | 0.133 mm² | 6.944 mm² | 预留 28% 白区供时钟树缓冲器与金属绕线 |
| 片上 SRAM 容量与硬宏面积 | 64 KiB 对应 0.090 mm² | 32 MiB 对应 14.167 mm² | 含外围开销，NPU 存储占核心达 59.25% |
| 模拟与高速接口硬宏面积 | 0.050 mm² | 2.800 mm² | 含锁相环时钟或高速内存总线物理层硬宏 |
| 核心需求边长对比焊盘内边长 | 0.523 mm 小于 1.980 mm | 4.890 mm 大于 2.000 mm | MCU 为 144 焊盘（55 um），NPU 为 160 焊盘 |
| 几何受限形态与最终裸片面积 | 焊盘受限，总面积 5.198 mm² | 核心受限，总面积 26.936 mm² | 外加双侧 150 um 高焊盘环后的裸片总尺寸 |

## 性能、面积效率与能效的同口径诚实核算

锁定面积与成本后，流片立项还须在诚实工程标尺下审计性能、功耗与面积（performance, power, and area，简称 PPA）提炼出的品质因数（figure of merit，简称 FoM）。衔接第 5.2 节屋顶线模型，芯片级评估依赖三大指标。第一是峰值算力与有效吞吐率：每颗硬件乘加器（multiply-accumulate，简称 MAC）单拍完成一次乘法与一次累加，行业统一计为 2 次基础操作；含 $N_{\text{MAC}}$ 颗乘加器、主频 $f_{\text{clk}}$ 的芯片理论稠密峰值算力为 $P_{\text{peak}} = 2 \times N_{\text{MAC}} \times f_{\text{clk}}$，整数单位记作每秒万亿次运算（tera operations per second，简称 TOPS），乘以受访存带宽与流水气泡制约的实际负载利用率 $\eta_{\text{arch}}$（典型 30% 至 75%）即得持续有效吞吐率。第二是映射单位硅成本算力产出的面积效率 $P / A_{\text{die}}$（单位 $\text{TOPS/mm}^2$）。第三是能量效率 $E_{\text{power}} = P / W_{\text{total}}$（单位 $\text{TOPS/W}$），由 $1\ \text{W} = 1\ \text{J/s}$ 可知 $1\ \text{TOPS/W}$ 严格倒数等价于每次操作消耗 1 皮焦耳电能（$1\ \text{pJ/op}$），而片上 SRAM 读写能耗高出定点算术数倍至十余倍，片外动态随机存取存储器（dynamic random-access memory，简称 DRAM）访存能耗更高出两至三个数量级[^365-horowitz-2014]。

[^365-horowitz-2014]: 纳米 CMOS 工艺下算术运算、片上 SRAM 读写与片外 DRAM 访存的皮焦耳级能耗差距基准，参见 Mark Horowitz 发表于 2014 年国际固态电路会议（ISSCC）的报告《Computing's Energy Problem (and what we can do about it)》。

审读商业白皮书时必须拆解三类常见失真手法：一是隐去低位宽与二选四结构化稀疏（2:4 sparsity，每 4 个权重至少含 2 个零值从而把名义算力乘 2）前提去对比稠密 INT8 或 FP16 基线；二是裁剪面积分母，仅除以裸乘加阵列局部面积而剔除占大头的片上 SRAM 与外围接口；三是跨电压频率角拼接，由动态功耗定律 $P_{\text{dyn}} = \alpha_{\text{sw}} C_{\text{load}} V_{\text{DD}}^2 f_{\text{clk}}$ 可知，下调电压至 0.55 V 低频区虽令算力大幅回落，单次操作能耗却随 $V_{\text{DD}}^2$ 平方级下降，拿高压高频角报算力同时拼凑低压低频角报最高 $\text{TOPS/W}$，虚构了绝无可能同刻并存的工作点。下面的 `audit_ppa_fom` 函数定量量化了上述虚高倍率。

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

如下表所示，16,384 颗稠密 INT8 乘加器在单一标称点（0.85 V、1.25 GHz、全片 25.0 mm²、整片总功耗 16.0 W、真实负载利用率 64%）下的诚实峰值为 40.96 TOPS、持续有效吞吐 26.21 TOPS、全片面积效率 1.638 TOPS/mm²、整片能效 2.56 TOPS/W（0.3906 pJ/op）；若套用 2 倍稀疏、仅除 6.25 mm² 裸阵列并拼接 0.55 V 低频角（400 MHz、1.60 W），账面面积效率虚高 8.0 倍，能效亦虚高 6.4 倍。

| 审计评估维度 | 失真拼接与分母裁剪口径 | 同口径诚实系统工程基准 | 虚高失真倍率与工程审计结论 |
|---|---|---|---|
| 算力与精度稠密度声明 | 81.92 TOPS（隐含 2:4 稀疏） | 稠密 INT8 峰值 40.96 TOPS，有效 26.21 TOPS | 稀疏倍率翻倍且掩盖 64% 端到端有效负载效率 |
| 面积效率分母与数值 | 仅除 6.25 mm² 阵列得 13.107 TOPS/mm² | 除以 25.0 mm² 完整裸片得 1.638 TOPS/mm² | 虚高 8.0 倍，漏计占全片四分之三的缓存与接口面积 |
| 工作点与能量效率数值 | 拼接 0.55 V 低频角报 16.384 TOPS/W | 同在 0.85 V、1.25 GHz 整片 16 W 得 2.56 TOPS/W | 虚高 6.4 倍（真实 0.3906 pJ/op），两工作角互斥 |

严谨的芯片架构对比必须恪守同工艺、显式锁定精度稠密度、统一完整裸片面积及单一 $(V_{\text{DD}}, f_{\text{clk}})$ 工作点整片实测功耗，并同步声明批大小与端到端延迟。从清零 DRC、LVS、LEC 与电学可靠性违例的流片签核，到扫描链 ATPG 与片上 MBIST 冗余自修复，再到 300 mm 晶圆负二项良率与 6T SRAM 微缩放缓划定的面积成本高压线，单颗大芯片在逼近 $858\ \text{mm}^2$ 曝光场极限与热密度墙时已触及单裸片物理天花板。如何依托芯粒异构集成、2.5D/3D 先进封装、近阈值电压电路以及开源电子设计自动化生态突破这一边界，将在第 3.6.6 节中展开。

## 参考来源

| 来源文献或课程资料 | 作者或机构 | 年份与出处 | 对应本节核心内容 |
|---|---|---|---|
| Computer Architecture: A Quantitative Approach (6th Edition) | John L. Hennessy, David A. Patterson | 2017, Morgan Kaufmann (Chapter 1) | 300 mm 晶圆 DPW 边缘损耗公式、负二项式聚类良率模型与面积超线性成本定律 |
| CMOS VLSI Design: A Circuits and Systems Perspective (4th Edition) | Neil H. E. Weste, David Money Harris | 2010, Addison-Wesley | 流片前 DRC / LVS / ERC 签核、刻蚀天线效应与 CMP 填充、焊盘受限面积规划 |
| Essentials of Electronic Testing for Digital, Memory and Mixed-Signal VLSI Circuits | Michael L. Bushnell, Vishwani D. Agrawal | 2000, Springer | 固定型粘连与跳变延迟故障建模、扫描触发器 SDFF 移位链、ATPG 敏化与 MBIST 行进测试 |
| Computing's Energy Problem (and what we can do about it) | Mark Horowitz (Stanford University) | 2014, IEEE ISSCC Plenary | 纳米 CMOS 算术单元、片上 SRAM 读写与片外 DRAM 访存的皮焦耳级物理能耗标尺 |
| Efficient Processing of Deep Neural Networks | Vivienne Sze, Yu-Hsin Chen, Tien-Ju Yang, Joel S. Emer | 2020, Springer | 智能加速器片上存储面积主导效应、工作负载有效利用率与同口径品质因数评估规范 |
