# RowHammer 与内存读干扰

在 3.4.1 对动态随机存取存储器（Dynamic Random-Access Memory，简称 DRAM，指以微型晶体管配对电容阵列表征数据并依赖周期充电保活的主存器件）内部结构的剖析中，主存的数据持久性建立在按周期刷新以抵消电容自然漏电的电路契约之上；在 4.1.8 对虚拟内存与页表隔离的讲解中，操作系统内核依托处理器内存管理单元（Memory Management Unit，简称 MMU，指负责将进程虚拟地址翻译为物理地址并执行读写权限检查的硬件模块）将不同安全域映射到互不交叠的物理页框，默认只要不向某物理页发起写操作，该页存储的比特便绝不会改变。紧接 9.1.6 讨论的不改写数据、仅凭微结构时序差异窃密的侧信道攻击，本小节转向更具破坏力的跨层物理完整性攻击，即行锤击（RowHammer，指高频重复访问特定内存行并通过硅片寄生耦合隔空翻转相邻物理行比特的现象）与广义内存读干扰。在完全合法的用户态指令权限之内，无特权普通进程只需高速反复读取自身拥有的内存行，就能跨越纳米级硅片间距加速相邻物理行的电容失荷，在从未获准触碰的内核页表物理行中直接篡改比特，击穿操作系统与虚拟化平台的硬件隔离边界。

## 子阵列读干扰物理机理与微结构绕过

要理解合法读取操作为何能隔空改写相邻物理内存的数据，须回到 DRAM 存储体（Bank，指芯片内配备独立二维存储阵列与行缓冲器的基本并行访问单元）内部的子阵列（Subarray）微观电路。在每个子阵列中，海量单晶体管单电容（One-Transistor One-Capacitor，简称 1T1C，指由单个访问晶体管控制单个存储电容通断的最小存储单元）排列成二维矩阵。同一行单元的访问晶体管栅极共同接入一条水平金属导线即字线（Wordline，简称 WL，用于选通整行存储单元的电压控制线），同一列单元的源漏极共同接入一条垂直金属导线即位线（Bitline，简称 BL，用于在存储单元与放大器之间传递电荷的信号线），位线底端汇入由读出放大器（Sense Amplifier，指能够感知位线微弱电压偏移并将其放大锁存为完整逻辑电平的差分电路）组成的行缓冲器（Row Buffer，指暂存当前已打开整行数据的片上锁存阵列）。每个微型存储电容仅容纳数十飞法（$\text{fF}$，$10^{-15}\text{ F}$）量级的电荷，依靠电容电压处于判决阈值 $V_{\text{th}}$ 上方或下方来表征二进制比特。

在 DRAM 物理电路层，每一次跨越行缓冲器的读取都包含完整的破坏性读出、锁存回写与关行预充电周期。内存控制器先下发行激活命令 `ACT`（Activate，开启指定行），将目标字线电压从低电平抬升至高驱动电压 $V_{\text{PP}}$；整行访问晶体管随即导通，各单元电容将电荷泄放至位线；读出放大器放大锁存微弱电压偏移后，顺着仍处导通状态的晶体管将电荷重新充回电容完成数据恢复。待列读取结束，若控制器需访问同一存储体的另一行，须先下发预充电命令 `PRE`（Precharge，关闭当前行并复位位线），将当前字线拉回低电平以关断访问晶体管，同时把位线电位复位至参考电平 $V_{\text{DD}}/2$。正常工况下，关断态单元虽会经晶体管亚阈值漏电缓慢失荷，只要控制器在联合电子设备工程委员会（JEDEC）规定的刷新窗口 $t_{\text{REFW}}$（DDR3 与 DDR4 常温标准为 $64\text{ ms}$，DDR5 标准为 $32\text{ ms}$）内按时刷新补足电荷，单元电压便始终维持在 $V_{\text{th}}$ 的安全一侧。

随着半导体制程微缩至 30 纳米及 10 纳米级节点，相邻字线间的物理间距收窄至数十纳米以内，寄生电路耦合在紧邻行之间显著抬头，构成了读干扰（Read Disturbance，指对一行执行高频读取或长时导通反而扰动相邻未访问行电荷状态的物理失效效应）的微观根源。承受密集电压跳变的内存行称为攻击行（Aggressor Row），与其在硅片上紧邻排布的内存行称为受害行（Victim Row）。每次攻击行字线在低电平与高电压 $V_{\text{PP}}$ 之间切换，均经由三条物理途径加速受害行电容失荷：一是字线间寄生电容电磁耦合在受害行字线上感应出瞬态电压毛刺，使本应严密关断的受害行访问晶体管短暂跨入微弱亚阈值导通区，令电荷向位线泄漏；二是字线间桥接缺陷与栅氧界面态在强电场应力下抬高寄生漏电流；三是衬底热载流子与电荷陷阱注入，攻击行开关期间注入硅衬底的自由电子扩散至受害行电容结点并中和存储电荷。单次激活造成的失荷极微弱，但在单个刷新窗口 $t_{\text{REFW}}$ 内反复叠加数千至数万次后，受害电容电压便会在下一次周期刷新到来之前跌穿 $V_{\text{th}}$。定义在单刷新窗口内足以令相邻受害行至少一个脆弱单元翻位的最小累计激活次数为临界翻转阈值 $N_{\text{RH}}$，其物理耦合路径与电压衰减过程如下图所示。

![DRAM 子阵列 1T1C 单元的跨行字线寄生耦合途径，以及受害行电容在刷新窗口内累计激活超过临界阈值后跌穿判决阈值发生位翻转的电压演化。](fig/dram_disturbance_physics.svg){width=92%}

在通用计算机上触发读干扰，无特权用户程序须率先穿透处理器多级缓存与存储体行缓冲器两道微结构屏障。第一道屏障是 3.3.1 介绍的片上高速缓存（包括一级缓存、二级缓存与末级缓存）。若程序只反复加载同一虚拟地址，首次缺失取回后，后续数百万次加载均在数纳秒内命中片上静态随机存取存储器（SRAM），不会向主存发出任何总线事务。穿透缓存主要有三种手段：其一是调用无特权缓存冲刷指令，例如 x86 架构允许用户态直接执行的 `clflush` 或 `clflushopt`，每次读取后强制将目标缓存行逐出全部片上缓存；其二是在禁用显式冲刷指令的沙箱（如浏览器 JavaScript 运行时）中，复用 9.1.6 的缓存冲突驱逐集（Eviction Set，指映射到同一末级缓存组的一组内存地址集合），轮番访存依靠容量冲突将攻击行挤出末级缓存[^917-1]；其三是借助绕过缓存的非临时访存指令或外设直接内存访问（Direct Memory Access，简称 DMA，指允许外设不经处理器核心直接读写主存的传输机制）直达 DRAM。

第二道屏障是存储体行缓冲器。即便每次读取都冲刷了片上缓存，若程序只反复访问同一内存行 $X$，采用开放页策略（Open-Page Policy，指访存完成后保持当前行开启以期待后续同页命中的控制器调度策略）的内存控制器发现请求仍命中行缓冲器中的 $X$，便仅下发列读取命令而不开关字线。因此，攻击程序须在同一存储体内至少挑选两条不同物理行 $X$ 与 $Y$ 交替访问，迫使行缓冲器每次遭遇行冲突（Row Buffer Conflict，指待访行与当前已打开行不同而必须先预充电关行再激活新行的事件），持续产生高频 `ACT` 与 `PRE` 开关循环。

按攻击行相对受害行的空间构型，敲击分为单侧敲击（Single-Sided RowHammer，仅一条攻击行紧邻受害行，另一条冲突行位于同体远处）与双侧夹击（Double-Sided RowHammer，精选将受害行 $R$ 夹在正中的两条紧邻行 $R-1$ 与 $R+1$ 交替激活）。双侧夹击使每次交替访问均对受害行施加紧邻电磁与载流子应力，两侧耦合在空间上叠加，显著压低 $N_{\text{RH}}$ 并扩大翻转密度。在真实物理坐标系下，距离攻击行 $\pm 1$ 的紧邻行承受逾 $95\%$ 的位翻转，而在先进微缩节点上，距离 $\pm 2$ 乃至 $\pm 3$ 的次邻行也会出现次级波及，这一空间扩散范围称为波及半径（Blast Radius）。

工程实践中还存在一个关键电路现象：电容漏电永远表现为高电荷向低电荷单向流失，但实测攻击既能制造由 1 变 0 的翻转，也能制造由 0 变 1 的翻转。根源在于 DRAM 子阵列普遍采用折叠位线（Folded Bitline，指将正相位线与反相位线成对交错排布以抑制共模噪声的差分读出布线）结构。接入正相位线的存储单元称为真单元（True-Cell），以高电荷编码逻辑 1、低电荷编码逻辑 0，电容失荷恒表现为 1 变 0 的单向翻转；接入互补反相位线的存储单元称为反相单元（Anti-Cell），以高电荷编码逻辑 0、低电荷编码逻辑 1（读出时经反相放大器还原），电容失荷在软件视角下恰恰表现为 0 变 1 的单向翻转。单侧与双侧夹击几何、波及半径及真反相单元编码极性如下图所示。

![穿透片上缓存与行缓冲器屏障的三步微结构流程，单侧敲击对比双侧夹击的波及半径分布，以及真单元与反相单元决定逻辑翻转方向的机理。](fig/hammer_patterns_blast.svg){width=92%}

## 跨代工艺微缩与芯片实测表征

自 Yoongu Kim 等人于 2014 年发表奠基性实测研究[^917-2]以来，学术界对涵盖 DDR3、DDR4、LPDDR4、DDR5 与高带宽内存（High Bandwidth Memory，简称 HBM，指通过硅通孔三维堆叠多片存储芯片以提供极宽位宽的主存封装）的数千颗商业颗粒开展了跨代物理表征[^917-3]，量化揭示了读干扰随工艺微缩急剧恶化的趋势。在 2010 年以前较宽松制程制造的旧款 DDR3 模组上，单窗口满负荷敲击极少触发翻位；而在 2012 至 2013 年出厂的 DDR3 模组中，三大主流厂商逾 $85\%$ 的受测模组均出现可重复位翻转，最小双侧临界翻转阈值 $N_{\text{RH}}$ 约为 $139{,}000$ 次。随着工艺推进至 20 纳米及 1x、1y、1z 乃至 1-alpha 纳米节点，电容容值与字线间距进一步萎缩，最小 $N_{\text{RH}}$ 在早期 DDR4 上降至约 $35{,}000$ 次，在 2020 年前后的晚期 DDR4 上跌破 $10{,}000$ 次，在先进 LPDDR4 与早期 DDR5 最脆弱子阵列上更跌至约 $4{,}800$ 次。

将持续下探的 $N_{\text{RH}}$ 与单个刷新窗口所能容纳的最大行激活次数对比，能够直观量化攻防算术悬殊。在常温标准 DDR4 内存中，刷新窗口 $t_{\text{REFW}} = 64\text{ ms} = 6.4 \times 10^7\text{ ns}$，窗口内控制器按平均刷新间隔 $t_{\text{REFI}} = 7.8\,\mu\text{s}$ 均匀下发 $8192$ 次周期刷新命令 `REF`，每次刷新引发刷新恢复停顿 $t_{\text{RFC}} \approx 350\text{ ns}$，合计占用 $8192 \times 350\text{ ns} = 2{,}867{,}200\text{ ns} \approx 2.87\text{ ms}$。扣除刷新停顿后，单存储体仍保有 $61{,}132{,}800\text{ ns}$ 有效开关时间。一次完整行激活加预充电周期受最小行周期时间 $t_{\text{RC}} = t_{\text{RAS}} + t_{\text{RP}} \approx 32\text{ ns} + 14\text{ ns} = 46\text{ ns}$ 约束，因此 DDR4 单存储体单窗口最大有效行激活预算为

$$W_{\text{eff,DDR4}} = \left\lfloor \frac{t_{\text{REFW}} - 8192 \times t_{\text{RFC}}}{t_{\text{RC}}} \right\rfloor = \left\lfloor \frac{6.4 \times 10^7 - 2{,}867{,}200}{46} \right\rfloor = 1{,}328{,}973$$

在早期 $N_{\text{RH}} = 139{,}000$ 时，单窗口激活容量约为阈值的 $9.5$ 倍；待先进节点 $N_{\text{RH}}$ 降至 $4{,}800$ 时，有效激活预算高达阈值的 $\lfloor 1{,}328{,}973 / 4{,}800 \rfloor = 276$ 倍。即便 DDR5 标准将常温刷新窗口减半至 $t_{\text{REFW}} = 32\text{ ms}$（取 $8192$ 次刷新、$t_{\text{RFC}} = 295\text{ ns}$ 与 $t_{\text{RC}} = 46\text{ ns}$），有效激活预算 $W_{\text{eff,DDR5}} = 643{,}116$ 次仍达 $4{,}800$ 次阈值的 $133$ 倍，足以让攻击者在单个刷新窗口内连续敲翻上百行或穿插数十条诱饵行。单窗口有效激活预算核算函数 `window_activation_budget` 如下所示。

```python
def window_activation_budget(
    t_refw_ms: float = 64.0, t_rc_ns: float = 46.0, ref_cmds: int = 8192, t_rfc_ns: float = 350.0
) -> int:
    """核算单个存储体在一个刷新窗口内扣除周期刷新停顿后的最大行激活次数。"""
    active_ns = t_refw_ms * 1e6 - ref_cmds * t_rfc_ns
    return max(0, int(active_ns // t_rc_ns))
```

跨代临界阈值微缩趋势、单窗口激活余量与芯片级实测特性如下图所示。

![自 DDR3 至先进 LPDDR4 与 DDR5 的最小临界翻转阈值对数微缩曲线与刷新窗口激活预算对比，以及内部地址加扰、静态脆弱指纹、数据图案与温度缩放规律。](fig/scaling_budget_gap.svg){width=92%}

除阈值微缩外，大规模表征还揭示了四项深刻影响攻防工程的底层特性。第一是芯片内地址加扰（In-DRAM Address Scrambling，指颗粒行译码器前端通过专有异或变换与出厂冗余行重映射打乱逻辑行号与物理行序的电路设计）。内存控制器在总线上发出的相邻逻辑行号在硅片上往往相隔甚远，攻击者与依赖物理邻接关系的防护机制均需借助行冲突时序探测或双侧翻转相关性测试还原真实物理拓扑。第二是静态可重复脆弱指纹。哪一具体比特最易翻转由光刻、栅氧厚度局部涨落与界面态缺陷决定，属于出厂固化的芯片物理特征；实测表明同一模组在断电重启与数月运行后的脆弱位集合高度重合，赋予了对手先离线扫描再精准利用的确定性。第三是数据图案压差效应。相邻行与同列位线间的电压差直接驱动寄生漏电，当上下攻击行写入与中间受害行物理电荷态相反的行条纹图案（Row-Stripe Pattern，例如真单元区受害行存 1 而两侧存 0）时，诱发的位翻转数量远高于全同图案。第四是温度与刷新缩放。静态数据保持漏电随温度升高呈指数恶化，而高频读干扰受界面电荷陷阱捕获与释放时间常数调制，在许多颗粒上呈现出独特的中温敏感区间，意味着单纯高温老化筛选无法淘汰读干扰脆弱芯片；缩短刷新窗口 $t_{\text{REFW}}$ 仅能线性压缩单窗口激活余量，面对百倍余量远不够用。

## 新型读干扰：多边协同、半双步与字线长开

早期安全分析常将读干扰窄化为针对一两条固定攻击行的极高频开关，但工艺微缩与芯片逆向接连揭示了三类打破传统认知的新型读干扰形态。

第一类是多边协同与频域非均匀敲击。在单窗口逾百万次激活的充裕预算下，Pietro Frigo 等人于 2020 年提出的 TRRespass 攻击表明，攻击者可在同一存储体内同时编排 $m$ 条（例如 $8$、$16$ 乃至 $24$ 条）攻击行轮番激活，仅用其中两条夹住受害行，其余 $m - 2$ 条作为扰乱硬件追踪表的诱饵攻击行（Decoy Aggressors）[^917-4]。以 $1.32 \times 10^6$ 次窗口预算平摊给 $20$ 条行，每条行仍分得逾 $66{,}000$ 次激活（双侧合计逾 $132{,}000$ 次），远超先进节点数千次的 $N_{\text{RH}}$。Patrick Jattke 等人于 2022 年提出的 Blacksmith 频域非均匀敲击进一步证明，当硬件采样器仅在周期刷新前后特定相位抽检激活命令时，按特定频率、相位与振幅编排非均匀序列，即可让诱饵行精准占据采样窗口、真实攻击行隐匿于盲区相位[^917-5]。

第二类是 Google 团队与 Andreas Kogler 等人于 2022 年系统披露的半双步远距耦合（Half-Double，指借助核心攻击行施加强电场预应力、再由紧邻中间行的少量激活充当非线性接力放大器去翻转距离为 2 远邻行的三行耦合效应）[^917-6]。在早期节点上，距离攻击行 $R$ 为 $2$ 的远邻行 $R+2$ 几乎不受扰动；但在亚 20 纳米高密度工艺下，高频敲击 $R$ 会先使距离 $1$ 的中间行 $R+1$ 积聚严重亚阈值扰动，此时即便中间行 $R+1$ 自身仅发生数十次激活（远不足以单独诱发翻转），其字线导通也会与来自 $R$ 的强电场应力发生非线性耦合接力，直接跨越中间行敲翻 $R+2$。颇具讽刺意味的是，现代芯片内部的近邻防护电路在察觉 $R$ 遭高频敲击后，会自动对距离 $1$ 的 $R+1$ 发起数十次预防补刷，结果芯片自己的保护动作恰好充当了半双步接力放大器，亲手翻转了本应受隔离的距离 $2$ 内核行。

第三类是 Haocong Luo 与 Onur Mutlu 团队于 2023 年揭示的字线长开读干扰（RowPress，指拉长攻击行单次字线导通时间以诱发持续横向电场漏电、从而大幅压低翻位所需激活次数的新型读干扰机制）[^917-7]。传统 RowHammer 让每次激活维持在最小行有效时间 $t_{\text{RAS,min}}$（约 $32$ 至 $35\text{ ns}$）便立刻预充电以追求开关频率；RowPress 则反其道而行之，激活攻击行后令字线长时间维持在高驱动电压 $V_{\text{PP}}$（单次导通时长 $t_{\text{ON}} \gg t_{\text{RAS,min}}$，达数微秒乃至逼近 $t_{\text{REFI}} = 7.8\,\mu\text{s}$）。在开放页策略下，无特权程序只需连续读取同一攻击行内不同列偏移的多个缓存行并配合 `clflush`，内存控制器便会自动保持该字线常开。持续高电平偏置使紧邻受害行访问晶体管持续处于强横向电场之下，栅极诱导漏电与亚阈值泄漏按导通时长 $t_{\text{ON}}$ 连续抽走电容电荷，将单窗口翻位所需的 `ACT` 总次数锐减一至两个数量级（从数千上万次降至数百次，高温下甚至仅需数十次），直接令只统计 `ACT` 次数、不计量导通时长 $t_{\text{ON}}$ 的纯激活计数防线失灵。RowPress 与 Half-Double 的物理机理对比如下图所示。

![传统短脉冲高频开关 RowHammer 与 RowPress 微秒级字线长开持续漏电的时序对照，以及 Half-Double 借距离 1 近邻补刷接力翻转距离 2 远邻行的耦合路径。](fig/rowpress_halfdouble.svg){width=92%}

为在同一电荷失荷模型中统一刻画高频开关、RowPress 长开与 Half-Double 距离 2 接力，可将单次紧邻激活的等效归一化流失记为 $1 + \alpha_{\text{press}} \max(0, (t_{\text{ON}} - t_{\text{RAS,min}}) / t_{\text{RAS,min}})$，其中 $\alpha_{\text{press}}$ 为单位标准导通时长的长开漏电折算系数。设受害单元基准双侧阈值 $N_{\text{RH}} = 10{,}000$、最小开启时间 $t_{\text{RAS,min}} = 35\text{ ns}$ 且 $\alpha_{\text{press}} = 0.08$。传统短脉冲敲击（$t_{\text{ON}} = 35\text{ ns}$）单次等效损耗为 $1.0$，累计 $9{,}000$ 次时仍留 $10\%$ 电荷余量，需满 $10{,}000$ 次方翻位，设在 $T = 2{,}400$ 的纯激活计数器会提前四次拦截；而改用 RowPress 将每次导通拉长至 $t_{\text{ON}} = 4{,}235\text{ ns}$（超额 $120$ 倍 $t_{\text{RAS,min}}$）后，单次等效流失跃升至 $1.0 + 0.08 \times 120 = 10.6$ 倍，仅需 $960$ 次激活便令累计流失达 $960 \times 10.6 / 10{,}000 = 1.0176 > 1.0$，总耗时仅约 $4.08\text{ ms}$，在纯激活计数器的 $2{,}400$ 次阈值之下悄然完成翻位。统一物理电荷流失与真反相单元翻转模拟函数 `simulate_disturbance_flip` 如下所示。

```python
def simulate_disturbance_flip(
    events: list[tuple[int, float]], n_rh: int = 10_000,
    t_ras_ns: float = 35.0, alpha_press: float = 0.08, relay_d2: float = 0.12, anti_cell: bool = False,
) -> dict[str, object]:
    """模拟单刷新窗口内受害单元在字线开关、RowPress 长开与距离 2 接力下的电荷流失与翻转。"""
    leak, has_d1 = 0.0, any(abs(d) == 1 for d, _ in events)
    for dist, t_on_ns in events:
        eff = 1.0 + alpha_press * max(0.0, (t_on_ns - t_ras_ns) / t_ras_ns)
        if abs(dist) == 1 or (abs(dist) == 2 and has_d1):
            leak += (eff if abs(dist) == 1 else relay_d2 * eff) / n_rh
    flipped, init_bit = leak >= 1.0, (0 if anti_cell else 1)
    return {"charge_margin": max(0.0, 1.0 - leak), "flipped": flipped,
            "bit": (init_bit, (1 - init_bit) if flipped else init_bit)}
```

## 端到端系统提权与纠错码绕过

单个底层物理位翻转经由主动智能对手的内存布局编排（Memory Massaging，指借助合法内存分配与释放操作将特定高价值内核或受害者对象诱导落入预设脆弱物理页框的技术），即可迅速升级为全系统权限提升或密码信任根崩塌。最具里程碑意义的端到端利用范式是 Mark Seaborn 与 Thomas Dullien（Google Project Zero）于 2015 年公开的页表项喷射（Page Table Entry Spraying，简称 PTE Spray）内核提权攻击[^917-8]。回顾 4.1.8 的 x86-64 四级页表，每张底层页表占据 4 KiB 物理页框，容纳 512 个 64 位页表项（Page Table Entry，简称 PTE），每个页表项记录权限标志与高位物理页框号（Physical Frame Number，简称 PFN，指明虚拟页对应的底层物理页地址）。操作系统依靠将页表本身严密置于内核专属物理页来维系进程隔离。

PTE 喷射提权通过四步彻底瓦解这一隔离防线。第一步为离线模板扫描，无特权进程申请大片用户内存并在己方相邻物理行上执行双侧夹击，筛选出偏移恰好对齐 64 位页表项 PFN 字段且极性匹配的可重复脆弱物理页框 $R$。第二步为释放与内存喷射，进程保留上下两条攻击行 $R-1$ 与 $R+1$，唯独调用 `munmap` 将中间页框 $R$ 归还内核空闲页分配器；随后用 `mmap` 对小型共享文件建立横跨数吉字节虚拟空间的密集映射并触发缺页，迫使内核在物理内存中喷射铺满成千上万张带用户可读写权限的底层页表，高概率令某张页表恰好落入刚释放的页框 $R$。第三步为双侧敲翻 PFN，进程反复交替读取合法持有的 $R-1$ 与 $R+1$，隔空翻转 $R$ 中某页表项 PFN 字段的一位比特；由于物理内存中已铺满数千张属于该进程的页表页，翻转后的新 PFN 极高概率恰好指向该进程自己的另一张活跃页表页。第四步为页表自映射（Self-Referential Mapping，指用户可写虚拟页经 MMU 翻译后直接指向一张活跃页表物理页本身的状态）全权接管，此后无特权进程只需像读写普通数组一样改写该虚拟页中的 64 位页表项，便能将任意内核代码页、进程凭据结构体 `cred` 或同宿主机其他租户虚拟机内存映射进自身地址空间自由读写，瞬间夺取最高控制权。

在跨虚拟机共享宿主机的云计算场景中，Kaveh Razavi 等人于 2016 年提出的 Flip Feng Shui 攻击证明读干扰同样能定向瓦解公钥密码基础设施[^917-9]。攻击虚拟机利用宿主机内存重复数据删除机制（将内容相同的只读物理页合并共享），把受害虚拟机缓存的 OpenSSH 或软件源 GPG 公钥证书诱导至己方双侧攻击行之间；敲翻 RSA 公钥模数 $N = p \cdot q$ 的单比特后，受损合数 $N'$ 极大概率含小素因子，攻击者可在数分钟内分解 $N'$ 并签发受害虚拟机完全信任的恶意软件更新或登录凭证；若敲击基于中国剩余定理的 RSA 签名运算中间态，还可结合 Bellcore 故障注入仅凭一枚错签反推完整私钥。

服务器领域长期寄望于纠错码内存（Error-Correcting Code Memory，简称 ECC 内存，指附加冗余校验位以自动纠正或检出存储比特错误的内存模组）充当天然盾牌。数据中心广泛部署汉明类单错纠正双错检测码（Single-Error-Correcting and Double-Error-Detecting，简称 SEC-DED，为每 64 位数据字附加 8 位校验位组成 72 位码字，可静默纠正 1 位错并检出 2 位错停机），其底层编码构造将在 9.1.8 详细推导。面对自然随机宇宙射线粒子轰击，两个独立错误同落一个 64 位字的概率微乎其微；但在主动智能对手面前，Lucian Cojocar 等人于 2019 年提出的 ECCploit 攻击彻底打破了 ECC 免疫神话[^917-10]。一方面，内存控制器纠正单比特错并触发后台写回或中断记账时，会引发可被用户态高精度计时器捕获的微秒级访存延迟毛刺，形成一条 ECC 纠错延迟侧信道，使对手能在硬件静默修补之下逐字定位含多个脆弱位的 64 位码字；另一方面，SEC-DED 线性分组码的最小汉明距离仅为 4，对手在同一 64 位字内敲翻 2 位即可远程触发不可纠正机器检查异常（Machine Check Exception，简称 MCE）导致宿主机宕机，而同时敲翻满足特定线性校验关系的 3 位时，算出的 8 位伴随式（Syndrome，指校验矩阵与受损码字相乘所得的错误定位向量）会与某个单比特错伴随式完全碰撞，诱使控制器零报警地误翻转第 4 个完好比特，在全套服务器 ECC 保护下重新完成静默页表篡改。PTE 喷射提权与 ECCploit 绕过链路如下图所示。

![无特权进程通过四步页表项喷射实现页表自映射全权接管的提权闭环，以及 ECCploit 借纠错延迟侧信道定位多脆弱字并制造三位伴随式碰撞静默绕过服务器 SEC-DED ECC 的流程。](fig/pte_spray_ecc_bypass.svg){width=92%}

## 工业界缓解演进与芯片内黑盒失守

面对持续收紧的物理阈值，整机厂商、存储颗粒制造商与 JEDEC 标准组织在过去十年间先后部署了多代缓解方案，其攻防演进直观印证了 9.1.1 阐述的“主动对手区别于随机故障”与“开放设计优于晦涩保密”两条安全工程准则。

最早部署的应急措施是在主板 BIOS/UEFI 固件中倍增全局刷新率，将标准 $64\text{ ms}$ 刷新窗口压缩至 $32\text{ ms}$（$2\times$）乃至 $16\text{ ms}$（$4\times$）。该方案面临两重硬约束：一是高昂的全局性能与能耗税，全机海量内存无论是否存在恶意访存均须加倍停顿刷新，随单颗芯片容量增长带动 $t_{\text{RFC}}$ 攀升，有效带宽与待机功耗受损显著；二是难以弥补的算术缺口，即便强开 $4\times$ 刷新，单存储体在 $16\text{ ms}$ 窗口内仍可执行逾 $3.3 \times 10^5$ 次激活，相对先进节点 $4{,}800$ 次的 $N_{\text{RH}}$ 仍余留近 $70$ 倍攻击空间，靠纯全局刷新的倍率封堵在带宽上完全不可行。

随后在 DDR4 与 LPDDR4 世代，三大颗粒厂商普遍在芯片内部集成了黑盒目标行刷新（Target Row Refresh，简称 TRR，指在 DRAM 芯片外围硅片中维护微型热点行追踪表并在周期刷新间隙顺带补刷高频行紧邻受害行的硬件机制）。表面看，芯片内 TRR 对处理器侧完全透明，无需改动内存控制器与总线协议。然而受限于颗粒外围极狭小的控制逻辑面积，逆向实测揭示商业 TRR 往往仅配备 $12$ 至 $16$ 个定长追踪槽位，并试图靠隐瞒表项容量、最近最少使用（Least Recently Used，简称 LRU）等替换策略及采样相位来维持安全假象，直接违背了柯克霍夫开放设计原则。

TRRespass 与 Blacksmith 彻底击穿了这一黑盒防线[^917-4][^917-5]。当黑盒追踪表仅有 $S = 16$ 个槽位且按 LRU 替换时，攻击者在每轮先交替激活 $2$ 条真实攻击行，紧接着轮番访问 $18$ 条诱饵行（合计 $20 > 16$ 条行）。在每次 `REF` 检查点到来之前，后到达的诱饵行便将真实攻击行反复挤出 16 项微型表并抹除其历史计数值；待 `REF` 间隙到来时，TRR 电路只看到留在表内的诱饵行并错刷诱饵邻居，夹在真实攻击行之间的受害行则在毫无补刷的状态下迅速跨过 $N_{\text{RH}}$ 发生翻位，其失效机理如下图所示。

![传统双侧敲击下 16 槽位芯片内黑盒 TRR 准确拦截补刷，对比 TRRespass 用 18 条诱饵行反复冲刷定长表挤出真实攻击行导致受害行漏刷翻位的攻防对照。](fig/trr_vs_trrespass.svg){width=92%}

复现定长黑盒 LRU 表在双行敲击下有效、在 20 行诱饵序列下遭挤出失守的审计函数 `trr_fixed_table_audit` 如下所示。

```python
def trr_fixed_table_audit(
    aggressor_seq: list[int], table_slots: int = 16, ref_period: int = 160
) -> dict[str, int]:
    """模拟定长最近最少使用替换的芯片内黑盒 TRR 在多行诱饵敲击下的漏刷累积次数。"""
    table: dict[int, int] = {}
    lru: list[int] = []
    unmitigated: dict[int, int] = {}
    peak_unmitigated = 0
    for idx, row in enumerate(aggressor_seq, start=1):
        unmitigated[row] = unmitigated.get(row, 0) + 1
        peak_unmitigated = max(peak_unmitigated, unmitigated[row])
        if row in table:
            table[row] += 1
            lru.remove(row)
            lru.append(row)
        else:
            if len(table) >= table_slots:
                old = lru.pop(0)
                del table[old]
            table[row] = 1
            lru.append(row)
        if idx % ref_period == 0 and table:
            top_row = max(table, key=lambda r: table[r])
            del table[top_row]
            lru.remove(top_row)
            unmitigated[top_row] = 0
    return {"peak_unmitigated": peak_unmitigated, "tracked_rows": len(table)}
```

吸取黑盒 TRR 全面失守的教训，JEDEC 在 DDR5 标准中迈出了内存控制器与颗粒显式协同的关键一步[^917-11]。首先是刷新管理（Refresh Management，简称 RFM，指要求内存控制器追踪各存储体滚动累积激活数并在达标时显式下发专属补刷命令的接口标准）。控制器为每个存储体维护一个滚动累积激活计数器（Rolling Accumulated ACT，简称 RAA），每发出一次 `ACT` 将 RAA 加一；当 RAA 触及颗粒模式寄存器声明的阈值时，控制器暂停常规访存并显式下发专属 `RFM` 命令，将充足的额外预防补刷时隙正式交还给颗粒，解决了极端多行敲击下标准 `REF` 间隙捉襟见肘的问题。由于初代 RFM 仍交由芯片内部自行挑选补刷目标，最新演进的按行激活计数（Per-Row Activation Counting，简称 PRAC，指直接在 DRAM 存储阵列每一行内扩充原生计数字段以实现全行精确计数的 DDR5 修订规范）进一步将激活计数器直接嵌入每一行阵列内部：每次行打开与关闭时在行缓冲器内原位完成读出、递增与回写，一旦某行计数逼近安全上限，颗粒立即拉低告警退避引脚 `ABO`（Alert Back-Off）通知内存控制器暂停访存并执行定向补刷，从接口标准层面向无盲区确定性防护靠拢。

## 可证明的架构级防护体系

沿着公开算法细节、提供严格数学安全上界且控制片上硬件成本的体系结构设计原则，学术界发展出四类极具代表性的开放设计防护范式，覆盖无状态概率补刷、紧凑确定性流计数、混合阵列计数协同与主动调度节流解耦，其核心机制与权衡如下图所示。

![遵循开放设计原则的四类架构级防护范式对比：无状态概率补刷 PARA、紧凑流计数 Graphene、混合计数 Hydra 与 DDR5 RFM/PRAC，以及主动节流 BlockHammer 与随机行交换 RRS。](fig/arch_defenses_compare.svg){width=92%}

第一类范式是无状态概率相邻行激活（Probabilistic Adjacent Row Activation，简称 PARA）[^917-2]。PARA 高度契合 9.1.1 的机制经济性原则，在内存控制器内不设任何计数表（零字节 SRAM 状态），仅在每次打开或关闭物理行 $R$ 时，由硬件伪随机数发生器以极小的独立概率 $p$ 当场向紧邻的 $B$ 条物理行（覆盖 $\pm 1$ 时 $B = 2$，覆盖 $\pm 1, \pm 2$ 时 $B = 4$）下发预防补刷激活。正因完全无状态，任意数量的多行诱饵均无法将其挤出。若临界阈值为 $N_{\text{RH}}$，某受害行连续承受 $N_{\text{RH}}$ 次紧邻敲击却一次未被抽中补刷的单窗口漏防概率上界为

$$P_{\text{win\_fail}} = (1 - p)^{N_{\text{RH}}} \le e^{-p N_{\text{RH}}}$$

设系统要求在连续满负荷受攻击 $Y$ 年（折合总刷新窗口数 $M_{\text{win}}$）内累计发生哪怕一次翻位的总失效率不超过 $\varepsilon$，由联合界 $M_{\text{win}} (1 - p)^{N_{\text{RH}}} \le \varepsilon$ 反解得最小抽签概率

$$p = 1 - \left(\frac{\varepsilon}{M_{\text{win}}}\right)^{1 / N_{\text{RH}}}$$

其平均附加行激活比例即为 $B \cdot p$。设定 $Y = 5$ 年（$t_{\text{REFW}} = 64\text{ ms}$ 下 $M_{\text{win}} \approx 2.465 \times 10^9$）且 $\varepsilon = 10^{-15}$：在早期 DDR3 阈值 $N_{\text{RH}} = 139{,}000$、$B = 2$ 时，$p \approx 4.04 \times 10^{-4}$，附加激活开销仅 $0.081\%$；然而当先进节点 $N_{\text{RH}}$ 降至 $4{,}800$ 且波及半径扩大至 $B = 4$ 时，$p$ 升至 $0.01164$，附加激活比例攀升至 $4.65\%$（若 $N_{\text{RH}}$ 进一步下探至 $1{,}000$ 更达 $21.8\%$），且纯按激活次数抽签的 PARA 需知晓物理相邻拓扑，也难以感知微秒级长开 RowPress 漏电。PARA 概率与额外激活比例核算函数 `para_required_prob` 如下所示。

```python
def para_required_prob(
    n_rh: int,
    target_fail_prob: float = 1e-15,
    years: float = 5.0,
    t_refw_ms: float = 64.0,
    blast_neighbors: int = 2,
) -> dict[str, float]:
    """计算无状态概率防护 PARA 达到给定年限可靠性指标所需的补刷概率 p 与额外激活占比。"""
    total_windows = (years * 365.25 * 86400.0 * 1000.0) / t_refw_ms
    per_win_budget = target_fail_prob / total_windows
    p = 1.0 - math.exp(math.log(per_win_budget) / n_rh)
    return {"prob_p": p, "extra_act_ratio": blast_neighbors * p}
```

第二类范式是紧凑确定性流计数架构 Graphene[^917-12]。若朴素地为单秩 $16$ 个存储体、每存储体 $131{,}072$ 行各配一个 $12$ 位片上 SRAM 计数器，仅单秩便消耗 $3.0\text{ MiB}$ 高速存储，多通道服务器难以承受。Yeonhong Park 等人敏锐洞察到：单刷新窗口内单个存储体最多发生 $W_{\text{max}}$ 次激活，因此有机会跨过半窗口保护阈值 $T = \lfloor N_{\text{RH}} / 2 \rfloor$（取半值以防跨刷新窗口边界头尾拼接）的高频行数量绝不可能超过 $\lfloor W_{\text{max}} / T \rfloor$ 条。基于 Misra-Gries 频繁项数据流算法，Graphene 为每个存储体仅配置 $k = \lfloor W_{\text{max}} / T \rfloor$ 个槽位与 $1$ 个溢出保底计数器 `spill`（窗口伊始表空且 `spill` 置 0）。每次激活行 $r$ 时按三条确定性规则更新：若 $r$ 在表中则将其计数加 1；若 $r$ 不在表中且表未满、或存在计数恰好等于 `spill` 的槽位，则占用空位或替换该槽位并将 $r$ 计数置为 `spill` 加 1；若表已满且全部 $k$ 项计数均严格大于 `spill`，则将 `spill` 加 1。每当某行表内计数值跨越 $T$ 的整数倍，控制器即对其相邻行执行预防补刷，且窗口中途绝不将该行计数清零。

Graphene 的严格零漏报可由简明不变式证得。由归纳法知，任意未在表中的行真实激活数不超过 `spill`，且每次激活要么令表内计数和增 1、要么在全部 $k$ 项均严格大于 `spill` 时令 `spill` 增 1，故全窗口恒满足 $(k + 1) \cdot \text{spill} \le W_{\text{max}}$。取 $k = \lfloor W_{\text{max}} / T \rfloor$ 即得 $(k + 1) T > W_{\text{max}}$，从而全窗口任意时刻严格满足 $\text{spill} \le T - 1 < T$。因此，任何行在真实激活满 $T$ 次前必已入表并触及整数值 $T$；一旦达 $T$，因后续恒有 $\text{spill} < T \le \text{table}[r]$，该行永远不再满足替换条件而被永久钉在表中，每真激活 $T$ 次必精准补刷一次，任意诱饵流均无法使其漏报。在 $N_{\text{RH}} = 4{,}800$（$T = 2{,}400$）、$W_{\text{max}} = 1{,}328{,}973$ 的单秩 $16$ 体配置下，每体仅需 $k = 553$ 个槽位（每项 $17$ 位行号加 $21$ 位计数共 $38$ 位，加 $12$ 位溢出计数），全秩仅占 $42{,}048\text{ B} \approx 41.06\text{ KiB}$ 片上 SRAM，较 $3.0\text{ MiB}$ 全行表压缩 $74.8$ 倍（在 DDR5 的 $32\text{ ms}$ 窗口下压缩逾 $150$ 倍）。Graphene 核心防护实现 `graphene_misra_gries_guard` 如下所示。

```python
def graphene_misra_gries_guard(seq: list[int], t: int, w_max: int) -> dict[str, int]:
    """基于 Misra-Gries 频繁项与溢出保底计数器实现窗口内零漏报确定性预防补刷。"""
    slots, table, gap, spill, peak, refs = max(1, w_max // t), {}, {}, 0, 0, 0
    for row in seq[:w_max]:
        gap[row] = gap.get(row, 0) + 1
        evict = next((r for r, c in table.items() if c == spill), None)
        if row in table: table[row] += 1
        elif len(table) < slots or evict is not None:
            if len(table) >= slots and evict is not None: del table[evict]
            table[row] = spill + 1
        else: spill += 1
        if table.get(row, -1) > 0 and table[row] % t == 0: refs, gap[row] = refs + 1, 0
        peak = max(peak, gap[row])
    return {"num_slots": slots, "spill": spill, "refreshes": refs, "max_gap": peak}
```

当未来工艺将 $N_{\text{RH}}$ 进一步压低至 $1{,}000$ 次乃至数百次时，Graphene 所需槽位数 $k \propto 1/T$ 会随之线性膨胀。为此，第三类范式 Hydra 架构（Moinuddin Qureshi 等人，2022 年）提出混合层次计数思路[^917-13]：将完整按行计数表存放在 DRAM 自身的极小保留空间内，在处理器内存控制器片上仅维护一张粗粒度行组计数表（Group Counter Table，简称 GCT，跟踪连续多行总激活和）与微型行计数高速缓存（Row Counter Cache，简称 RCC）。只要某行组的累计激活尚未越过低警戒线，控制器便根本无需读写 DRAM 中的细粒度行计数，几乎消除额外主存带宽开销；一旦某行组进入活跃态，再按需将对应行计数加载进片上 RCC 精确追踪并触发补刷。Hydra 以区区数十千字节片上 SRAM 即可平滑扩展至亚千次超低阈值，与前述 DDR5 RFM 及颗粒内原位计数 PRAC 标准形成了内存控制器端与颗粒端互补的演进路线。

第四类范式跳出被动替攻击者补刷邻行的局限，转向事前主动调度节流或动态物理行重映射。以 A. Giray Yağlıkçı 等人于 2021 年提出的 BlockHammer 为代表的主动节流架构[^917-14]，在内存控制器前端部署两组按半窗口轮换的计数布隆过滤器（Counting Bloom Filter，基础原理见 8.3.1，具备允许极低哈希误报、但绝无漏报的单边误差性质）。一旦某行累计干扰负载触及警戒水位，控制器直接将其列入黑名单并在调度层强制拉长该行后续 `ACT` 请求的发射间隔，从源头压制恶意线程而不消耗共享存储体补刷带宽，也完全免除了获知芯片内部物理相邻拓扑的苛刻前提。尤为可贵的是，主动节流框架可无缝抵御 RowPress 长开干扰：一方面设置单次字线最大开启时长上限 $t_{\text{ON,max}}$，另一方面在每次关行时将超额导通时长 $(t_{\text{ON}} - t_{\text{RAS,min}})$ 折算为等效干扰增量计入过滤器，同步拦截高频脉冲与微秒长开攻击。融合导通时长的主动节流判定函数 `blockhammer_time_throttle` 如下所示。

```python
def blockhammer_time_throttle(
    events: list[tuple[int, float]],
    throttle_limit: float,
    t_ras_ns: float = 35.0,
    alpha_press: float = 0.08,
) -> set[int]:
    """将行激活次数与长开导通时长折算为等效干扰负载，识别需在调度层主动节流的高危行。"""
    loads: dict[int, float] = {}
    for row, t_on_ns in events:
        extra_on = max(0.0, (t_on_ns - t_ras_ns) / t_ras_ns)
        loads[row] = loads.get(row, 0.0) + (1.0 + alpha_press * extra_on)
    return {r for r, load in loads.items() if load >= throttle_limit}
```

在动态物理空间解耦方向，Gururaj Saileshwar 等人于 2022 年提出的随机行交换（Randomized Row-Swap，简称 RRS，指借助内存控制器行间接映射表在热点行达到翻转门槛前将其数据与同存储体内随机远端行互换的架构）[^917-15]每当热点行激活触及分段阈值（如 $N_{\text{RH}} / 6$）时，便将其与同体随机物理行交换数据并更新映射表，使针对同一虚拟地址的持续敲击被打散到存储体各处，无需获知内部地址加扰与半双步波及半径即可阻断空间累积（代价为行迁移拷贝带宽与映射表开销）。在存量无新硬件机器上，操作系统还可通过内核页分配器在安全域与不可信用户域之间预留空白保护行（Guard Rows，如 CATT 与 ZebRAM 方案）实施软件物理隔离，但面对 $\pm 2$ 波及半径与内部加扰会承受 $20\%$ 至 $50\%$ 的物理容量折损，因此高安全生产环境通常以硬件确定性计数或调度节流兜底，叠加操作系统敏感结构隔离构成纵深防线。

纵观全节，RowHammer、Half-Double 与 RowPress 共同揭示了数字逻辑抽象之下模拟电路物理边界的脆弱性：主动智能对手能将纳米级寄生耦合放大为击穿页表隔离与服务器纠错码的跨层武器。若将本小节中蓄意集中施压的智能对手，替换为自然界中服从随机统计分布的宇宙射线粒子轰击、电源瞬态毛刺与器件老化磨损，系统面对的命题便从对抗性完整性安全转向高可靠容错与纠错编码工程，这正是下一小节 9.1.8 将系统剖析的内容。

[^917-1]: Daniel Gruss、Clémentine Maurice 与 Stefan Mangard 于 2016 年在 DIMVA 会议发表《Rowhammer.js: A Remote Software-Induced Fault Attack in JavaScript》，证明无需显式 `clflush` 指令、仅凭末级缓存组相联冲突驱逐集即可在浏览器沙箱内远程触发 DRAM 位翻转。

[^917-2]: Yoongu Kim、Ross Daly、Jeremie Kim 等人于 2014 年在第 41 届 ACM/IEEE International Symposium on Computer Architecture（ISCA）发表奠基论文《Flipping Bits in Memory Without Accessing Them: An Experimental Study of DRAM Disturbance Errors》，首次大规模实测揭示商业 DDR3 DRAM 读干扰位翻转规律并提出无状态概率防护架构 PARA。

[^917-3]: Jeremie S. Kim 等人于 2020 年在 ISCA 发表《Revisiting RowHammer: An Experimental Analysis of Modern DRAM Devices and Mitigation Techniques》，对逾 1500 颗多代 DDR3、DDR4 与 LPDDR4 芯片开展跨代微缩表征，测得先进工艺节点最小临界翻转阈值已跌至约 4800 次。

[^917-4]: Pietro Frigo 等人于 2020 年在 IEEE Symposium on Security and Privacy（S&P）发表《TRRespass: Exploiting the Many Sides of Target Row Refresh》，逆向剖析商业 DDR4 芯片内部黑盒定长表 TRR 机制并利用多边诱饵敲击实现全面绕过。

[^917-5]: Patrick Jattke 等人于 2022 年在 IEEE Symposium on Security and Privacy（S&P）发表《Blacksmith: Scalable Rowhammering in the Frequency Domain》，提出频域非均匀相位与振幅敲击序列，攻破了包括周期采样型 TRR 在内的全系受测商业 DDR4 模组。

[^917-6]: Andreas Kogler 等人（与 Google 团队合作）于 2022 年在第 31 届 USENIX Security Symposium 发表《Half-Double: Hammering From the Next Row Over》，揭示亚 20 纳米芯片上近邻行少量补刷将耦合应力非线性接力传递至距离 2 远邻行的三行物理效应。

[^917-7]: Haocong Luo、Ataberk Olgun、A. Giray Yağlıkçı、Onur Mutlu 等人于 2023 年在第 50 届 ISCA 发表《RowPress: Amplifying Read Disturbance in Modern DRAM Chips》，揭示延长单次字线导通时间引发持续横向漏电的新型读干扰机制，使翻位所需激活总次数锐减一至两个数量级。

[^917-8]: Mark Seaborn 与 Thomas Dullien（Google Project Zero）于 2015 年公开技术报告《Exploiting the DRAM Rowhammer Bug to Gain Kernel Privileges》，首次演示在无特权用户态利用双侧夹击与页表项喷射（PTE Spray）翻转 PFN 比特实现页表自映射与 Linux 内核完整提权。

[^917-9]: Kaveh Razavi 等人于 2016 年在第 25 届 USENIX Security Symposium 发表《Flip Feng Shui: Hammering a Needle in the Software Stack》，结合云宿主机跨虚拟机内存重复数据删除与双侧敲击定向篡改受害虚拟机的 RSA 公钥模数与软件源签名信任根。

[^917-10]: Lucian Cojocar、Kaveh Razavi、Cristiano Giuffrida 与 Herbert Bos 于 2019 年在 IEEE Symposium on Security and Privacy（S&P）发表《Exploiting Correcting Codes: On the Effectiveness of ECC Memory Against Rowhammer Attacks》（ECCploit），证明智能对手可借单错纠正延迟侧信道定位多脆弱字并在服务器 SEC-DED ECC 内存上达成静默篡改。

[^917-11]: 联合电子设备工程委员会（JEDEC）DDR5 同步动态随机存取存储器标准规范 JESD79-5（含后续修订版 JESD79-5C），定义了基于滚动累积激活计数的刷新管理（RFM）接口以及行内原位按行激活计数（PRAC）与告警退避引脚（ABO）协同协议。

[^917-12]: Yeonhong Park、Woosuk Kwon 等人于 2020 年在第 53 届 IEEE/ACM International Symposium on Microarchitecture（MICRO）发表《Graphene: Strong yet Lightweight Row Hammer Protection》，依托 Misra-Gries 频繁项流算法与溢出保底计数器以数十千字节片上存储实现严格零漏报确定性防护。

[^917-13]: Moinuddin Qureshi 等人于 2022 年在 IEEE International Symposium on High-Performance Computer Architecture（HPCA）发表《Hydra: Enabling Low-Overhead Mitigation of Row-Hammer at Ultra-Low Thresholds via Hybrid Tracking》，提出将全行计数器存于 DRAM 并辅以片上组计数表与行计数缓存的混合层次追踪架构。

[^917-14]: A. Giray Yağlıkçı 等人于 2021 年在 IEEE HPCA 发表《BlockHammer: Preventing RowHammer at Low Cost by Blacklisting Rapidly-Accessed DRAM Rows》，利用双计数布隆过滤器在内存控制器调度层主动延迟高频激活行，实现零额外补刷且兼顾共享内存服务质量。

[^917-15]: Gururaj Saileshwar 等人于 2022 年在 ACM ASPLOS 发表《Randomized Row-Swap: Mitigating Row Hammer by Breaking Spatial Correlation between Aggressor and Victim Rows》，通过在达阈值前动态随机互换热点物理行切断攻击行与固定受害邻行的空间累积关联。

## 参考来源

| 来源类型 | 文献、标准或课程章节 | 核心技术内容与核实要点 |
| --- | --- | --- |
| 奠基实测 | Yoongu Kim 等，《Flipping Bits in Memory Without Accessing Them》，ISCA，2014 年；Jeremie S. Kim 等，《Revisiting RowHammer》，ISCA，2020 年 | 跨代商业 DDR3/DDR4/LPDDR4 颗粒大规模读干扰表征、临界翻转阈值由 139K 跌至 4.8K 的微缩曲线、真反相单元极性与无状态概率防护 PARA |
| 系统提权 | Mark Seaborn, Thomas Dullien，《Exploiting the DRAM Rowhammer Bug to Gain Kernel Privileges》，Google Project Zero，2015 年；Daniel Gruss 等，《Rowhammer.js》，DIMVA，2016 年；Kaveh Razavi 等，《Flip Feng Shui》，USENIX Security，2016 年 | 缓存驱逐集无特权绕过、页表项喷射（PTE Spray）翻转 PFN 实现自映射内核提权，以及跨虚拟机页面去重下定向篡改 RSA 公钥模数 |
| 纠错绕过与黑盒击穿 | Lucian Cojocar 等，《Exploiting Correcting Codes》（ECCploit），IEEE S&P，2019 年；Pietro Frigo 等，《TRRespass》，IEEE S&P，2020 年；Patrick Jattke 等，《Blacksmith》，IEEE S&P，2022 年 | SEC-DED ECC 纠错延迟侧信道与三位伴随式碰撞静默篡改，芯片内黑盒定长表 TRR 逆向以及多行诱饵与频域非均匀绕过 |
| 新型读干扰物理 | Andreas Kogler 等，《Half-Double: Hammering From the Next Row Over》，USENIX Security，2022 年；Haocong Luo, Onur Mutlu 等，《RowPress: Amplifying Read Disturbance in Modern DRAM Chips》，ISCA，2023 年 | 亚 20 纳米工艺下近邻行微弱补刷接力翻转距离 2 远邻行的半双步耦合，以及延长字线导通时间令所需激活次数锐减一至两个数量级的 RowPress 机理 |
| 体系结构防护 | Yeonhong Park 等，《Graphene》，MICRO，2020 年；A. Giray Yağlıkçı 等，《BlockHammer》，HPCA，2021 年；Moinuddin Qureshi 等，《Hydra》，HPCA，2022 年；Gururaj Saileshwar 等，《Randomized Row-Swap》，ASPLOS，2022 年 | Misra-Gries 溢出保底零漏报流计数与片上 SRAM 压缩、双计数布隆过滤器调度节流、DRAM 承载混合层次追踪以及热点行动态随机交换 |
| 工业标准与课程 | JEDEC DDR5 规范 JESD79-5 / JESD79-5C（RFM 与 PRAC 章节）；苏黎世联邦理工学院（ETH Zürich）公开课程《Computer Architecture》与《Memory Systems》（Onur Mutlu 主讲） | 滚动累积激活计数与 DDR5 刷新管理（RFM）、行内原位按行激活计数（PRAC）及告警退避引脚（ABO）协议，与现代安全内存控制器设计讲义 |
