# 微型机器学习与端侧学习

在 6.3.1 至 6.3.4 中，我们依次学习了低比特量化、剪枝与知识蒸馏、MobileNet 等轻量网络以及硬件感知神经架构搜索。前四小节讨论的目标设备主要是配备数十吉字节（GB）显存的云端图形处理器服务器，或是搭载 4 至 12 GB 片外低功耗动态随机存取存储器（low-power dynamic random-access memory，简称 LPDDR DRAM）的智能手机处理器，它们均具备充裕的统一读写内存与操作系统支持。然而在智能传感器、可穿戴医疗贴片、农业环境节点与工业振动探头等物联网（Internet of Things，简称 IoT）场景中，每年出货数百亿颗的计算核心是成本不足一美元、功耗仅数毫瓦的微控制器（microcontroller unit，简称 MCU）。这类芯片既无片外 DRAM 也无通用操作系统，全部存储仅由数十至数百千字节（KB）的片上静态随机存取存储器（static random-access memory，简称 SRAM）与 1 至 2 兆字节（MB）的片上只读闪存（flash memory，简称 Flash）组成，可用内存比手机骤降四个数量级。与此同时，隐私保护与个性化适配还要求终端在出厂后直接利用本地流式样本执行在线微调，免除敏感原始数据上传云端的通信能耗与泄密风险。如何在百千字节级物理边界内完成高精度推理乃至本地训练，构成了微型机器学习（tiny machine learning，简称 TinyML）与端侧学习（on-device learning）的核心议题。

为便于初学者对照硬件建立清晰参照，本小节提及“CPU 主机”时专指在离线阶段承担架构搜索、反向图编译与代码生成的开发端计算机；提及“微控制器”或“端侧设备”时指现场裸机运行推理或本地更新的终端芯片；存储容量统一按 $1\text{ KB} = 1024\text{ B}$、$1\text{ MB} = 1024\text{ KB}$ 的二进制口径记账。本小节沿“协同推理削峰—端侧训练省内存—静态引擎与防遗忘”的三步脉络推进，整体逻辑如下图所示。

![本小节的逻辑结构导图。从物联网微控制器无片外 DRAM 的百千字节级非对称存储高墙与端侧隐私自适应诉求出发，依次剖析微型机器学习的算法系统协同推理与分块局部削峰、端侧反向传播激活内存优化与稀疏更新，以及量化感知梯度缩放、编译期静态训练引擎与持续学习防遗忘机制。](fig/roadmap.svg){width=94%}

全节第一部分将定量拆解微控制器只读 Flash 存权重、狭小读写 SRAM 存激活的非对称存储约束，讲解以 MCUNet 为代表的硬件感知搜索 TinyNAS 与免解释器推理引擎 TinyEngine 联合协同设计，并推导打破逐层屏障的分块局部推理（patch-based inference）如何将浅层峰值激活内存压低数倍。

第二部分将直面端侧本地训练的激活内存大山，从链式法则解释求取权重梯度为何迫使前向中间激活长期驻留 SRAM，辨析仅微调分类头、仅微调偏置项（BitFit）、激活重计算与低秩适配（low-rank adaptation，简称 LoRA）各自的内存账本与精度局限，随后详解稀疏层与稀疏张量更新如何在 256 KB SRAM 内实现高迁移精度。

第三部分将探讨端侧训练引擎与持续学习机制，推导全整数训练中梯度步长失配的根源及量化感知缩放（quantization-aware scaling，简称 QAS）修正法则，剖析将符号求导、死代码裁剪、原地更新重排与静态装箱全部前移至离线编译期的端侧训练引擎，最后对比弹性权重固化（elastic weight consolidation，简称 EWC）、潜在特征回放与轻量分支切换三类持续学习防遗忘路线的工程取舍。

读完本小节，读者应当能够区分微控制器只读 Flash 与读写 SRAM 对模型参数与峰值激活的非对称约束，说明 TinyNAS 与 TinyEngine 协同设计的机理并推导分块推理的感受野窗口与削峰收益；能够核算全量微调、仅分类头、仅偏置、低秩适配与稀疏通道更新的前向缓存开销，解释按输入通道切片缩减保存激活的代数原因；能够推导量化感知缩放因子 $s_W^{-2}$ 的来源，阐述编译期静态训练引擎的四步优化流水线，并对比三类端侧持续学习方法的适用场景（正文末尾附有简明参考解答，供学完对照自检）。

## 微控制器的非对称存储约束与微型机器学习协同设计

把深度学习模型推向物联网微控制器，首要挑战来自底层存储体系的突变。不同于挂载数吉字节片外 DRAM 的移动处理器，ARM Cortex-M4 或 Cortex-M7（如典型型号 STM32F746）等微控制器为将功耗压至数十毫瓦以内，省去了高功耗的片外 DRAM 控制器与内存管理单元，直接运行在裸机（bare-metal）物理地址空间上。其片上存储严格切分为物理特性悬殊的两部分，一部分是容量 1 至 2 MB 的嵌入式只读闪存（Flash），断电非易失但在运行期只能高速读取而无法按字节高频随机覆写（擦写需按扇区耗时数毫秒且寿命受限），专门存放编译后的机器码与离线冻结的权重常量；另一部分是容量仅 64 至 512 KB（STM32F746 为 320 KB）的片上读写 SRAM，支持单周期任意读写，独自承载函数调用栈以及神经网络运行期动态读写的全部中间激活张量与临时工作区。三级平台存储量级与 MCUNet 协同闭环如下图所示。

![三级计算平台的存储资源鸿沟、微控制器非对称物理边界以及 MCUNet 算法与推理引擎联合协同设计闭环。左栏展示微控制器由 MB 级只读 Flash 存权重与百 KB 级读写 SRAM 存激活构成的分离式约束；右栏展示 TinyNAS 架构搜索与 TinyEngine 编译生成式引擎如何相互配合突破固定运行时解释器的内存瓶颈。](fig/mcu_hierarchy.svg){width=94%}

“只读 Flash 比读写 SRAM 大一个数量级”的非对称格局深刻改变了模型压缩的重心。结合 6.3.1 的 8 比特整数（`INT8`）量化与 6.3.3 的 MobileNetV2 倒残差结构核算，宽度缩减后的轻量 MobileNetV2 经 `INT8` 量化可将总参数压入 1 MB Flash 以内；但审视其浅层高分辨率倒残差块，在输入 $160 \times 160$、输入通道 $16$、扩张倍数 $6$（扩张通道 $96$）时，单张 `INT8` 扩张特征图就占用 $160 \times 160 \times 96 = 2{,}457{,}600\text{ B} \approx 2400\text{ KB}$，加上跳跃连接需同时保留的输入残差张量（约 $400\text{ KB}$），单个浅层块的瞬时读写激活超过 $2.7\text{ MB}$，超出 320 KB SRAM 硬顶八倍以上！若单纯通过大幅缩小输入分辨率与全网通道来迁就 SRAM，表征容量又会急剧退化。

与此同时，TensorFlow Lite Micro 等基于运行时解释器（runtime interpreter）的传统嵌入式框架在微控制器上存在沉重开销，固件须将未用到的候选算子一并编入 Flash，运行期还要在 SRAM 中维护图拓扑表与张量描述符（常挤占数十 KB 内存），且每次调用均需重复解析维度与分支。针对这一瓶颈，Ji Lin 与 Song Han 等人在 MCUNet 中确立了算法与系统联合协同设计范式，将双阶段架构搜索 TinyNAS 与编译生成式引擎 TinyEngine 纳入统一闭环[^mcunet-v1]。

[^mcunet-v1]: Ji Lin、Wei-Ming Chen、Yujun Lin、John Cohn、Chuang Gan 与 Song Han 在 2020 年神经信息处理系统大会（NeurIPS）发表论文《MCUNet, Tiny Deep Learning on IoT Devices》，提出联合神经架构搜索 TinyNAS 与编译生成式引擎 TinyEngine 的协同设计，在 320 KB SRAM 与 1 MB Flash 的商用微控制器上将 ImageNet 分类准确率推升至 70% 以上。

在算法侧，针对不同微控制器横跨数倍的 SRAM 与 Flash 配比，TinyNAS 在训练前先从数百组“分辨率与基准宽度”候选搜索空间中随机采样满足目标芯片双硬顶的子网，依据“同内存上限下可容纳更高累积浮点运算量（FLOPs）的空间具备更高精度上限”的统计规律零成本定制最优搜索空间，随后训练一次权重共享超网并执行进化搜索。在系统侧，进化搜索直接以 TinyEngine 的静态内存规划器作为准入判据；TinyEngine 在 CPU 主机编译期读取确定子网的静态图，彻底剥离运行时解释器，只针对实际用到的算子与精确形状生成特化裸机 C 循环。此外，TinyEngine 分析全网张量从写入到消费完毕的精确生存期区间（lifetime interval），将非重叠张量紧凑装箱进单一全局静态数组；针对倒残差块内占内存最大的 $3 \times 3$ 深度可分离卷积，利用各通道独立运算的正交性实施原地深度卷积（in-place depthwise convolution），仅借助单通道大小的微型暂存区逐通道计算并原地覆写输入槽位，使深度卷积峰值内存从两倍扩张张量降至接近一倍。TinyEngine 将峰值 SRAM 削减约三分之二，省出的内存又在闭环中被 TinyNAS 转化为更高分辨率与通道宽度，兑现了系统优化对任务精度的显著增益。

## 分块局部推理与峰值激活内存削峰

即便经过生命周期装箱，只要引擎仍遵循“算完第 $l$ 层整张特征图、再算第 $l+1$ 层”的逐层执行（layer-by-layer execution）顺序，分层视觉骨干的激活占用就会呈现极端头重脚轻的失衡分布。网络前 3 至 5 层尚未经历多次降采样，高空间分辨率叠加通道扩张使前几层的瞬时激活需求比中深层高出四至八倍；占总层数八成的中深层运行时，超过七成片上 SRAM 处于闲置状态。

为削平浅层激活尖峰，Ji Lin 等人在 MCUNetV2 中提出按空间小块局部推进的分块推理（patch-based inference）[^mcunet-v2]。浅层卷积的空间感受野（receptive field）高度局域化，早期连续 $M$ 层组成的阶段将输入 $X^{(0)} \in \mathbb{R}^{H_0 \times W_0 \times C_0}$ 变换为经通道瓶颈或步长降采样后的紧凑特征图 $X^{(M)} \in \mathbb{R}^{H_M \times W_M \times C_M}$（$X^{(M)}$ 体积已很小，可完整驻留 SRAM）。分块推理将 $X^{(M)}$ 均匀切分为 $G \times G$ 个高宽为 $p \times p$ 的互不重叠输出小块。对任意 $p \times p$ 目标小块，调度器从第 $M$ 层反向递推每层依赖的局部窗口，设第 $l$ 层核尺寸为 $k_l$、步长为 $s_l$，输出有效高宽 $h_l \times w_l$ 所需的输入窗口高宽满足

$$h_{l-1} = (h_l - 1)\,s_l + k_l, \qquad w_{l-1} = (w_l - 1)\,s_l + k_l$$

以连续 $M$ 层步长为 $1$、核为 $3 \times 3$ 的无填充卷积阶段为例，每回退一层窗口高宽各增 $2$，回退 $M$ 层后所需输入小块精确为 $(p + 2M) \times (p + 2M)$。引擎每次只截取这一局部输入块在片上微型缓冲内串行跑完 $M$ 层，把算出的 $p \times p \times C_M$ 结果直接填入 $X^{(M)}$ 对应坐标并立即丢弃小块中间扩张激活；待 $G^2$ 个小块拼满 $X^{(M)}$ 后，中深层即切回零重复开销的常规逐层执行。两种执行模式的内存分布对照如下图所示。

[^mcunet-v2]: Ji Lin、Wei-Ming Chen、Han Cai、Chuang Gan 与 Song Han 在 2021 年神经信息处理系统大会（NeurIPS）发表论文《MCUNetV2, Memory-Efficient Patch-based Inference for Tiny Deep Learning》，提出空间分块局部推理与感受野重分配搜索，将峰值激活内存再压低 4 至 8 倍，在百 KB 内存微控制器上实现了实时人脸与行人检测。

![传统逐层全图推理与按空间小块分片局部推理（Patch-based Inference）的内存占用对比。左栏逐层执行被迫在浅层同时驻留整张高分辨率通道扩张特征图，造成严重超限的激活尖峰；右栏每次仅沿局部感受野截取带微小边界重叠的输入块在片上串行算完浅层多步，免除了全图中间扩张张量的实例化。](fig/patch_inference.svg){width=94%}

下面通过纯 Python 标准库编写的示意代码核验分块局部推理的数值等价性与削峰效果（完整代码与测试见配套仓库 `code/tinyml_ondevice.py` 与 `code/test.py`）。示例包含 $M = 3$ 层 $3 \times 3$ 卷积，将 $22 \times 22 \times 2$ 输入经两层 16 通道扩张图（$20 \times 20 \times 16$ 与 $18 \times 18 \times 16$）映射为 $16 \times 16 \times 4$ 的紧凑输出。

```python
def layerwise_stage_infer(x, kernels):
    """传统逐层全图推理，统计乒乓双缓冲机制下的峰值读写激活元素个数。"""
    cur = x
    peak_elems = 0
    for ker in kernels:
        nxt = valid_conv3x3_relu(cur, ker)
        cur_elems = len(cur) * len(cur[0]) * len(cur[0][0])
        nxt_elems = len(nxt) * len(nxt[0]) * len(nxt[0][0])
        peak_elems = max(peak_elems, cur_elems + nxt_elems)
        cur = nxt
    return cur, peak_elems


def patch_based_stage_infer(x, kernels, patch_hw):
    """按空间小块分片局部推进多层推理，消除浅层全图扩张中间激活尖峰。"""
    m_layers = len(kernels)
    h_in, w_in = len(x), len(x[0])
    h_out, w_out = h_in - 2 * m_layers, w_in - 2 * m_layers
    c_out = len(kernels[-1])
    stitched = [[[0.0] * c_out for _ in range(w_out)] for _ in range(h_out)]
    patch_peak = 0
    for r0 in range(0, h_out, patch_hw):
        for c0 in range(0, w_out, patch_hw):
            ph = min(patch_hw, h_out - r0)
            pw = min(patch_hw, w_out - c0)
            # 沿感受野反向截取覆盖当前输出小块所需的重叠输入区域
            cur = [row[c0 : c0 + pw + 2 * m_layers] for row in x[r0 : r0 + ph + 2 * m_layers]]
            for idx, ker in enumerate(kernels):
                nxt = valid_conv3x3_relu(cur, ker)
                c_e = len(cur) * len(cur[0]) * len(cur[0][0])
                n_e = len(nxt) * len(nxt[0]) * len(nxt[0][0])
                # 阶段末层输出直接写入紧凑拼接区，无需额外开辟独立输出块
                step_buf = c_e if idx == m_layers - 1 else (c_e + n_e)
                patch_peak = max(patch_peak, step_buf)
                cur = nxt
            for dr in range(ph):
                for dc in range(pw):
                    stitched[r0 + dr][c0 + dc] = cur[dr][dc]
    out_elems = h_out * w_out * c_out
    return stitched, out_elems + patch_peak
```

测试表明，两种模式产出的 $16 \times 16 \times 4$ 张量逐元素误差精确为 `0.0`，而峰值激活缓冲从逐层全图的 $20 \times 20 \times 16 + 18 \times 18 \times 16 = 11{,}584$ 个元素降至分块模式的 $16 \times 16 \times 4 + (8 \times 8 \times 16 + 6 \times 6 \times 16) = 2624$ 个元素，实现 $4.41$ 倍 SRAM 压缩。需注意相邻小块的输入窗口存在宽度为 $2M$ 的交界重叠区（halo overlap），会被重复读取与卷积；MCUNetV2 在搜索中配合“感受野重分配”，适度收窄浅层分块阶段的核尺寸与层数并在深层逐层阶段补足大核感受野，将边界重复计算开销压制在总运算量的 10% 以内。凭借低比特推理、编译期引擎与分块削峰，微型机器学习已在亚毫瓦常驻语音关键词唤醒（keyword spotting，简称 KWS）、低功耗相机视觉唤醒词（visual wake words，简称 VWW）及电机轴承高频振动异常监测等工业场景广泛应用，以微焦耳级本地判断过滤静默背景流，显著延长电池续航。

## 反向传播的激活内存大山与部分参数更新辨析

静态只读推理无法应对设备出厂后遭遇的开放环境分布偏移（distribution shift），例如家庭成员口音差异、穿戴电极个体阻抗变化或农田四季光照迁移。在弱网环境或医疗家居等高隐私红线场景下，终端必须在本地利用新样本微调参数。与实时推理追求极低单帧延迟不同，端侧微调多在设备闲置充电时低频运行，真正的硬约束落在了反向传播（backpropagation）引发的激活内存暴涨上。

审视第 $l$ 层线性或卷积变换 $y_l = W_l x_l + b_l$ 及非线性激活 $x_{l+1} = \sigma(y_l)$（如 $\operatorname{ReLU}(y_l) = \max(0, y_l)$）。纯推理在算出 $x_{l+1}$ 后即可立即覆写 $x_l$；而在反向传播中，给定上游输出梯度 $g_{y_l} = \frac{\partial \mathcal{L}}{\partial y_l}$，链式法则要求计算

$$g_{W_l} = \frac{\partial \mathcal{L}}{\partial W_l} = g_{y_l} x_l^\top, \qquad g_{b_l} = \frac{\partial \mathcal{L}}{\partial b_l} = \sum g_{y_l}, \qquad g_{x_l} = \frac{\partial \mathcal{L}}{\partial x_l} = W_l^\top g_{y_l}$$

且将 $g_{x_{l+1}}$ 传过 ReLU 还原 $g_{y_l}$ 时还需读取前向二值门控掩码 $\mathbb{I}(y_l > 0)$。由第一式 $g_{W_l} = g_{y_l} x_l^\top$ 可见，只要权重 $W_l$ 参与更新，前向输入激活 $x_l$ 就必须在片上 SRAM 中一直保存到前向走完全网且反向倒退回第 $l$ 层为止！全量微调的激活占用由此膨胀为全网各层激活的累加总和 $\sum_{l=1}^L |x_l|$，连同 SRAM 内可训权重副本，总内存需求较推理暴涨 6 至 20 倍。围绕如何削减这笔缓存，四类部分参数更新方案的内存与精度对比如下图所示。

![四类端侧参数更新范式的前向激活缓存与反向梯度流对比。全量微调须在 SRAM 中保留全网中间输入激活而严重超限；仅微调末端分类头虽省去骨干反向传播却因深层表征失配而损失精度；仅微调全网偏置项虽免存卷积输入张量却仍需为深层反向链路缓存非线性门控激活态；稀疏层与稀疏通道更新通过浅层截断与输入通道切片在百 KB 内存内兼顾表征容量与低缓存开销。](fig/sparse_update.svg){width=94%}

第一类方案仅微调末端分类头（head-only tuning），冻结全部骨干层而只更新末层 $W_L, b_L$。前向期间骨干特征图即用即弃，仅需缓存末端池化向量 $x_L$（数百字节），但冻结特征难以适应显著领域偏移，准确率常比全量微调低 10 至 25 个百分点。第二类方案仅微调全网偏置项（bias-only tuning，如 BitFit）。由于 $g_{b_l} = \sum g_{y_l}$ 不含输入 $x_l$，冻结全部卷积权重即可免存所有卷积输入张量；然而为把上游梯度一路传回第 $1$ 层，反向链路穿过每一层非线性门控时仍须读取前向保存的门控掩码（或归一化统计量），浅层高分辨率像素总量使这笔掩码依然占用数十 KB SRAM，且一维常数平移的表征容量有限。

在大内存边缘设备上常用的激活重计算（gradient checkpointing）与低秩适配（LoRA）在微控制器上同样面临物理局限。激活重计算仅保存 $\sqrt{L}$ 个阶段边界特征图、反向时重算段内前向以将缓存压至 $O(\sqrt{L})$，但微控制器上单张浅层高分辨率边界特征图本身就足以占满大半 SRAM。低秩适配将权重增量分解为秩 $r \ll \min(C_{\text{in}}, C_{\text{out}})$ 的小矩阵乘积 $\Delta W_l = B_l A_l$，虽能将大语言模型中占主导的可训参数与优化器状态压缩百倍，但在激活占主导的端侧卷积视觉网络中，下投影矩阵梯度 $\frac{\partial \mathcal{L}}{\partial A_l} = B_l^\top g_{y_l} x_l^\top$ 依然需要乘上完整的层输入激活 $x_l^\top$，前向激活缓存体积与全量微调完全相同。为此，Han Cai 等人在 TinyTL 中提出轻量残差学习[^tinytl-ref]，冻结主干高维扩张卷积以避免缓存膨胀中间激活，同时并联一条经 $2 \times 2$ 平均池化降采样的小通道分组卷积支路配合偏置更新，使反向传播仅需缓存降采样后的微型支路特征图。

[^tinytl-ref]: Han Cai、Chuang Gan、Ligeng Zhu 与 Song Han 在 2020 年神经信息处理系统大会（NeurIPS）发表论文《TinyTL, Reduce Memory, Not Parameters for Efficient On-Device Learning》，阐明端侧训练的首要瓶颈在于中间激活体积，并提出冻结主干配合低分辨率轻量残差支路的微调架构。

## 稀疏层与稀疏张量更新的内存精度协同寻优

当端侧预训练骨干结构固定、不宜外挂旁路模块时，Ji Lin 等人在 MCUNetV3 中提出稀疏层与稀疏张量更新（sparse layer and sparse tensor update），直接在原骨干内挑选高性价比参数子集更新，首次将视觉网络端侧训练峰值内存压入 256 KB 以内[^mcunet-v3]。该方法依托三条核心规律。

[^mcunet-v3]: Ji Lin、Ligeng Zhu、Wei-Ming Chen、Wei-Chen Wang、Chuang Gan 与 Song Han 在 2022 年神经信息处理系统大会（NeurIPS）发表论文《On-Device Training Under 256KB Memory》，提出稀疏层与稀疏张量更新、量化感知梯度缩放（QAS）与编译期静态训练引擎 Tiny Training Engine，在 256 KB SRAM 微控制器上实现高精度真机在线训练。

第一条规律是偏置反传的浅层截断。若在中深层第 $k$ 层（$1 < k \le L$）截断反向传播，只更新第 $k$ 至 $L$ 层偏置而彻底冻结前 $k-1$ 层，梯度传完第 $k$ 层即告终止，前 $k-1$ 层退化为纯无状态推理，浅层高分辨率门控掩码开销瞬间归零；实验表明越过中后段继续向浅层延伸偏置更新几乎无额外精度增益，中层截断可无损省下大笔内存。第二条规律是跨层内存性价比异构。倒残差块首层逐点升维卷积的输入是压缩后的窄瓶颈张量，缓存代价仅为后续 $6$ 倍扩张层的六分之一，且中后段低分辨率语义层的单位字节精度增益远高于浅层，因而只应稀疏挑出少数高收益层更新权重。

第三条规律是权重内部的“按输入通道切片更新”。当选中某卷积层 $W_l \in \mathbb{R}^{C_{\text{out}} \times C_{\text{in}}}$ 做比例为 $r \in (0, 1]$ 的局部更新时，若按输出通道切分权重行，求可训行梯度仍需乘上包含全部 $C_{\text{in}}$ 个通道的完整输入 $x_l$，激活缓存分毫未减。相反，若按输入通道下标子集 $S \subset \{1, \dots, C_{\text{in}}\}$（$|S| = r C_{\text{in}}$）及其补集 $\bar{S}$ 将权重按列分块为 $W_l = [W_{l,:,S},\; W_{l,:,\bar{S}}]$，冻结 $W_{l,:,\bar{S}}$ 而仅更新 $W_{l,:,S}$，由 $y_l = W_{l,:,S} x_{l,S} + W_{l,:,\bar{S}} x_{l,\bar{S}} + b_l$ 立得选中权重列的梯度为

$$\frac{\partial \mathcal{L}}{\partial W_{l,:,S}} = g_{y_l}\,x_{l,S}^\top$$

上式右端仅依赖被选中的 $|S|$ 个输入通道切片 $x_{l,S}$！前向传播只需将 $x_{l,S}$ 拷入保存区，其余 $(1 - r) C_{\text{in}}$ 个通道算完当即释放；向更浅层反传输入梯度 $g_{x_l} = W_l^\top g_{y_l}$ 则只需读取只读 Flash 中的完整权重 $W_l$，无需任何前向激活。按输入通道切片使前向激活缓存与 SRAM 可训权重副本同步实现了 $r$ 倍线性缩减。

在离线准备阶段，CPU 主机可测量各候选层在不同输入通道比例下的边际精度增益 $\Delta \operatorname{Acc}(l, r)$ 与精确内存代价 $\operatorname{Mem}(l, r)$，在线性可加近似下转化为分组多选背包规划，在每层至多选一种比例且总开销不超过预算 $B_{\text{SRAM}}$ 的约束下最大化累积增益。配套代码 `code/tinyml_ondevice.py` 中的 `training_sram_ledger` 与 `select_sparse_update_plan` 实现了精确字节记账与动态规划寻优，核心寻优函数如下所示。

```python
def select_sparse_update_plan(candidates, sram_budget):
    """在给定片上内存预算下，利用分组动态规划挑选精度增益最大的稀疏层与通道比例。"""
    by_layer = {}
    for layer_idx, ratio, acc_gain, cost_bytes in candidates:
        by_layer.setdefault(layer_idx, []).append((ratio, acc_gain, cost_bytes))
    dp = {0: (0.0, {})}
    for layer_idx in sorted(by_layer):
        nxt_dp = dict(dp)
        for used_b, (gain_so_far, plan_so_far) in dp.items():
            for ratio, gain, cost in by_layer[layer_idx]:
                nb, ng = used_b + cost, gain_so_far + gain
                if nb <= sram_budget and (nb not in nxt_dp or ng > nxt_dp[nb][0]):
                    nxt_dp[nb] = (ng, {**plan_so_far, layer_idx: ratio})
        dp = nxt_dp
    best_cost, (best_gain, best_plan) = max(dp.items(), key=lambda kv: (kv[1][0], -kv[0]))
    return {"gain": round(best_gain, 4), "cost_bytes": best_cost, "plan": best_plan}
```

在 `code/test.py` 的五层微控制器骨干核验中，全量微调需占用 $371{,}354\text{ B}$ 训练内存（超出 256 KB 上限），朴素 LoRA 仍需保存 $189{,}856\text{ B}$ 输入激活，全网偏置更新因浅层门控掩码仍占 $42{,}400\text{ B}$ 缓存，而第 $2$ 层截断配合深层稀疏输入通道更新将总训练内存压至 $55{,}562\text{ B}$（不足 55 KB），在小样本迁移中甚至不易过拟合而取得更高准确率。

## 量化感知梯度缩放与编译期静态端侧训练引擎

在裸机微控制器上真正跑通训练，还必须解决全整数梯度量级失配与动态自动微分框架开销两道系统难题。不同于服务器量化感知训练可在显存中维护 `FP32` 主权重与 Adam 一二阶动量（体积达 `INT8` 权重的 12 倍），微控制器可训权重直接以 `INT8` 整数 $q_W$（反量化为 $\hat{W} = s_W q_W$）驻留 SRAM，偏置以 `INT32` 整数 $q_b$（配联合步长 $s_b = s_W s_x$，反量化为 $\hat{b} = s_W s_x q_b$）存放，且只能运行零状态内存的朴素随机梯度下降（stochastic gradient descent，简称 SGD）。

当反向核函数直接在整数张量上求偏导时，整数域梯度与连续实数域真实梯度 $g_{\hat{W}} = \frac{\partial \mathcal{L}}{\partial \hat{W}}$、$g_{\hat{b}} = \frac{\partial \mathcal{L}}{\partial \hat{b}}$ 相差一次缩放系数

$$g_{q_W} = \frac{\partial \mathcal{L}}{\partial q_W} = s_W\,g_{\hat{W}}, \qquad g_{q_b} = \frac{\partial \mathcal{L}}{\partial q_b} = s_W s_x\,g_{\hat{b}}$$

若直接按全局学习率 $\eta$ 执行整数更新 $q_W^{\text{new}} \approx q_W - \eta\,g_{q_W}$ 并映射回实数权重空间 $\hat{W}^{\text{new}} = s_W q_W^{\text{new}}$，可得

$$\hat{W}^{\text{new}} \approx s_W\,(q_W - \eta\,g_{q_W}) = \hat{W} - (\eta\,s_W^2)\,g_{\hat{W}}, \qquad \hat{b}^{\text{new}} \approx \hat{b} - (\eta\,s_W^2 s_x^2)\,g_{\hat{b}}$$

由于缩放步长 $s_W, s_x \ll 1$ 且跨层跨通道波动剧烈，朴素整数更新相当于把权重有效学习率暗自乘上 $s_W^2$，又把偏置有效学习率多乘了 $s_x^2$，造成权重与偏置之间相差数百至上千倍（$s_x^{-2}$）的步长扭曲，令缺少 Adam 自适应归一化的 SGD 停滞或发散。量化感知缩放（QAS）利用编译期已知的静态缩放步长，预先将整数权重梯度乘上 $s_W^{-2}$、整数偏置梯度乘上 $(s_W s_x)^{-2}$，即令 $q_W^{\text{new}} = \operatorname{clip}(\lfloor q_W - \eta s_W^{-2} g_{q_W}\rceil, -127, 127)$ 且 $q_b^{\text{new}} = \lfloor q_b - \eta (s_W s_x)^{-2} g_{q_b}\rceil$，使两次缩放因子精确抵消，零额外内存恢复出与 `FP32` 完全对齐的更新轨迹。配套代码 `qas_quantized_sgd_step` 如下所示。

```python
def qas_quantized_sgd_step(q_w, s_w, q_b, s_x, grad_qw, grad_qb, lr, use_qas=True):
    """对比朴素整数梯度更新与量化感知缩放（QAS）修正后的定点权重偏置更新。"""
    s_b = s_w * s_x
    w_fix = (1.0 / (s_w * s_w)) if use_qas else 1.0
    b_fix = (1.0 / (s_b * s_b)) if use_qas else 1.0
    new_qw = [max(-127, min(127, int(round(q - lr * w_fix * g)))) for q, g in zip(q_w, grad_qw)]
    new_qb = [int(round(q - lr * b_fix * g)) for q, g in zip(q_b, grad_qb)]
    return new_qw, new_qb, [q * s_w for q in new_qw], [q * s_b for q in new_qb]
```

在训练运行时层面，通用框架每次迭代动态分配自动微分磁带、攒齐全部参数 `.grad` 缓冲区后才统一调用优化器，带来沉重内存负担。编译期静态端侧训练引擎（Tiny Training Engine，简称 TTE）将框架职责彻底前移至 CPU 主机离线阶段，通过四步流水线生成零解释器依赖的裸机 C 代码，整体流程与持续学习路线如下图所示。

![编译期静态端侧训练引擎（TTE）的四步离线编译优化流水线与端侧持续学习防遗忘三条路线对比。上半部展示 CPU 主机如何在离线阶段依次完成符号反向图展开与 QAS 注入、稀疏更新死节点裁剪、梯度算完当即原地更新重排以及静态生命周期内存装箱；下半部汇总端侧流式适应抑制灾难性遗忘的三类代表方法。](fig/compile_engine.svg){width=94%}

主机编译器第一步离线展开显式符号反向传播图并折叠 QAS 缩放常数；第二步按稀疏更新计划整块剪除截断点上游的反向死节点，并将前向激活保存节点重写为仅拷贝选中通道子集 $S$；第三步执行“算子重排与原地即时更新”，在反向回退至第 $l$ 层算出权重梯度 $g_{W_{l,:,S}}$ 的下一条语句立即插入原地权重修改，既省去跨越全网反向过程的持久权重梯度缓冲区，又让保存的切片激活 $x_{l,S}$ 在更新瞬间当即释放供浅层复用；第四步汇总全图张量精确生存期静态装箱，并针对微控制器单指令多数据（single instruction, multiple data，简称 SIMD）定点乘累加指令（如 Cortex-M7 的 `__SMLAD`）生成特化训练核函数，较通用框架削减 20 倍以上内存并实现数倍提速。

## 端侧持续学习与灾难性遗忘抑制机制

长年部署在现场的端侧设备面对按时间演进的非平稳数据流（non-stationary data stream），由于隐私规范与百千字节容量限制，历史旧任务 $\mathcal{D}_A$ 的原始样本早已清空。若直接在新任务 $\mathcal{D}_B$ 样本上做无约束梯度下降，新梯度会覆写维持旧任务判别所必需的共享参数，导致几十步内旧任务准确率彻底崩塌，即灾难性遗忘（catastrophic forgetting）。围绕如何在严苛端侧预算下平衡新知识可塑性与旧知识稳定性，端侧持续学习（continual learning）形成了三条代表路线。

第一条是参数重要度正则化路线，代表方法为弹性权重固化（EWC）[^ewc-ref]。模型在旧任务收敛至锚点 $\theta_A^*$ 后，不同参数维度对维持旧任务低损失的敏感度差异悬殊。EWC 用旧任务预测分布下的对角费舍尔信息矩阵（diagonal Fisher information matrix）$F_i = \mathbb{E}_{x \sim \mathcal{D}_A, y \sim p_{\theta_A^*}(\cdot \mid x)}[(\partial \log p_{\theta_A^*}(y \mid x) / \partial \theta_i)^2]$ 度量第 $i$ 维参数的曲率刚度，学习新任务 $\mathcal{D}_B$ 时附加二次弹性惩罚

$$\mathcal{L}_{\text{total}}(\theta) = \mathcal{L}_B(\theta) + \frac{\lambda}{2} \sum_{i} F_i\,\bigl(\theta_i - \theta_{A,i}^*\bigr)^2$$

使高曲率关键维度被锚定在 $\theta_{A,i}^*$ 附近，迫使新任务利用 $F_i \approx 0$ 的平坦冗余维度完成适配。在微控制器上，若为全网参数都存一份 $(\theta_A^*, F)$ 会耗费两倍模型内存；将 EWC 与稀疏层通道更新结合后，冻结在只读 Flash 中的主干天然免疫遗忘，设备只需为数千个稀疏可训参数维护锚点与费舍尔权重，仅占数千字节。配套代码 `estimate_diagonal_fisher` 与 `train_continual_ewc` 演示了这一过程，如下所示。

[^ewc-ref]: James Kirkpatrick 等人在 2017 年《美国国家科学院院刊》（PNAS）发表论文《Overcoming Catastrophic Forgetting in Neural Networks》，提出以对角费舍尔信息近似旧任务后验曲率、借二次惩罚保护关键参数的弹性权重固化（EWC）算法。

```python
def estimate_diagonal_fisher(weights, dataset):
    """在旧任务样本分布上按模型预测分布计算对角费舍尔信息重要度。"""
    fisher = [0.0] * len(weights)
    for x, _ in dataset:
        p = sigmoid(sum(w * xi for w, xi in zip(weights, x)))
        var_y = p * (1.0 - p)
        for i, xi in enumerate(x):
            fisher[i] += var_y * xi * xi
    return [f / len(dataset) for f in fisher]


def train_continual_ewc(w_init, dataset, lr, steps, fisher=None, w_anchor=None, ewc_lambda=0.0):
    """带弹性权重固化（EWC）二次正则惩罚的端侧流式适应更新。"""
    w = list(w_init)
    for _ in range(steps):
        grad = [0.0] * len(w)
        for x, y in dataset:
            err = sigmoid(sum(wi * xi for wi, xi in zip(w, x))) - y
            for i, xi in enumerate(x):
                grad[i] += err * xi / len(dataset)
        if fisher is not None and w_anchor is not None and ewc_lambda > 0.0:
            for i in range(len(w)):
                grad[i] += ewc_lambda * fisher[i] * (w[i] - w_anchor[i])
        w = [wi - lr * gi for wi, gi in zip(w, grad)]
    return w
```

在 `code/test.py` 的两任务顺序流式实验中，无正则微调（`ewc_lambda=0.0`）受新任务干扰特征误导覆写前两维旧判别权重，旧任务准确率从 `1.00` 跌至 `0.00`；启用 EWC 后前两维被精准锁定、后两维自由学习新信号，新旧任务准确率同时保持 `1.00`。

第二条路线是面向类别增量学习的极小缓冲区潜在特征回放（latent replay）[^latent-replay]。单一分类头不断增补新类别时需混入少量历史代表特征校准类间边界，但存一张 $128 \times 128 \times 3$ 原始图像需占 $48\text{ KB}$。潜在特征回放利用稀疏训练“浅中层冻结、仅深层可训”的分界，在冻结交界处直接截取高度降采样后的 `INT8` 中间特征（如 $4 \times 4 \times 32$ 仅占 $512\text{ B}$，缩小近百倍）存入环形缓冲区重放，同时省去冻结前段的重复前向运算。第三条路线是参数隔离的轻量分支切换，面向用户身份或机床工况显式已知的多域场景，共享只读 Flash 冻结主干，按当前用户或工况动态挂载仅占数十 KB 的专属稀疏补丁或低秩支路，从机制上实现跨场景零遗忘。在随后的 6.3.6 中，我们将进一步把高效模型与压缩思想拓展至时空开销更为庞大的视频理解、三维感知与生成模型。

[^latent-replay]: Lorenzo Pellegrini 等人在 2020 年 IEEE/RSJ 智能机器人与系统国际会议（IROS）发表论文《Latent Replay for Real-Time Continual Learning》，提出在冻结浅层交界处缓存紧凑中间特征替代原始图像重放。

## 本节核心问题参考解答

对应开篇学习目标中的四组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于微控制器非对称存储、MCUNet 协同设计与分块局部推理，微控制器无片外 DRAM，MB 级只读 Flash 约束静态代码与量化权重总大小，仅数十至数百 KB 的读写 SRAM 单独约束运行时读写激活峰值。MCUNet 将按芯片资源定制空间的 TinyNAS 与编译期剥离解释器、按生存期静态装箱并执行原地深度卷积的 TinyEngine 联合寻优，把省出的 SRAM 反哺给更高输入分辨率与通道宽度。分块局部推理（MCUNetV2）将早期高内存阶段末端紧凑输出切分为 $p \times p$ 局部小块，按 $h_{l-1} = (h_l - 1)s_l + k_l$ 反向截取带微小重叠边界的输入块在片上串行跑完早期多层，免存全图中间扩张张量，输出严格等价而峰值激活压低 4 至 8 倍。

关于端侧微调激活账本与按输入通道稀疏更新，求权重梯度 $g_{W_l} = g_{y_l} x_l^\top$ 迫使前向输入激活 $x_l$ 驻留至反向阶段，令全量微调内存较推理膨胀数倍。仅调末端分类头内存极省但表征失配；仅调全网偏置虽免存卷积输入张量，却仍须为深层反传保存浅层高分辨率非线性门控态且表达受限；朴素 LoRA 虽压缩可训参数，但求下投影矩阵梯度 $\frac{\partial \mathcal{L}}{\partial A_l} = B_l^\top g_{y_l} x_l^\top$ 仍须缓存完整输入激活 $x_l$。稀疏层与稀疏张量更新（MCUNetV3）在中深层截断反传省去浅层门控缓存，并对高收益层按输入通道列子集 $S$ 切片更新权重；因 $\frac{\partial \mathcal{L}}{\partial W_{l,:,S}} = g_{y_l} x_{l,S}^\top$ 仅依赖被选中的通道切片 $x_{l,S}$，前向缓存得以同步按比例线性缩减。

关于量化感知梯度缩放（QAS）与编译期静态训练引擎（TTE），在无 `FP32` 主权重与无 Adam 动量的全整数 SGD 中，由 $\hat{W} = s_W q_W$ 与 $\hat{b} = s_W s_x q_b$ 直接对整数变量求导并更新会在实数空间造成 $\Delta \hat{W} \propto s_W^2$ 与 $\Delta \hat{b} \propto s_W^2 s_x^2$ 的步长扭曲；QAS 预先乘回编译期已知的 $s_W^{-2}$ 与 $(s_W s_x)^{-2}$ 零内存恢复全精度收敛轨迹。TTE 在主机离线阶段依次展开符号反向图并注入 QAS 常数、裁剪冻结死节点并切片激活保存算子、重排反向算子使每层算出权重梯度后当即原地更新权重并释放激活（省去持久梯度区）、最后执行静态生存期装箱生成定点 SIMD 裸机 C 核函数。

关于端侧持续学习三条防遗忘路线的取舍，流式无约束微调会覆写旧任务关键参数导致灾难性遗忘。弹性权重固化（EWC）用对角费舍尔信息 $F_i$ 施加二次惩罚锁定关键维度，配合稀疏更新仅在数千可训参数上维护旧锚点，适合零样本缓存预算下的连续域适应；潜在特征回放在冻结层交界处缓存数百字节量化降采样特征替代数十 KB 原始图像混洗重放，适合需校准新旧类边界的类别增量学习；参数隔离轻量分支共享只读 Flash 主干并按显式用户或工况切换数十 KB 专属补丁，适合任务标识已知的零遗忘多场景切换。

## 参考来源

- Ji Lin、Wei-Ming Chen、Yujun Lin、John Cohn、Chuang Gan 与 Song Han，MCUNet, Tiny Deep Learning on IoT Devices，《Advances in Neural Information Processing Systems》（NeurIPS，2020 年），微控制器非对称存储建模、TinyNAS 搜索空间定制与 TinyEngine 编译期推理引擎协同设计
- Ji Lin、Wei-Ming Chen、Han Cai、Chuang Gan 与 Song Han，MCUNetV2, Memory-Efficient Patch-based Inference for Tiny Deep Learning，《Advances in Neural Information Processing Systems》（NeurIPS，2021 年），按空间小块局部推进的分块推理削峰与感受野重分配搜索
- Han Cai、Chuang Gan、Ligeng Zhu 与 Song Han，TinyTL, Reduce Memory, Not Parameters for Efficient On-Device Learning，《Advances in Neural Information Processing Systems》（NeurIPS，2020 年），端侧反向传播激活内存瓶颈剖析与冻结主干配合轻量残差支路的微调准则
- Ji Lin、Ligeng Zhu、Wei-Ming Chen、Wei-Chen Wang、Chuang Gan 与 Song Han，On-Device Training Under 256KB Memory，《Advances in Neural Information Processing Systems》（NeurIPS，2022 年），MCUNetV3 稀疏层与稀疏输入通道更新、量化感知梯度缩放（QAS）及编译期静态训练引擎 Tiny Training Engine
- James Kirkpatrick 等，Overcoming Catastrophic Forgetting in Neural Networks，《Proceedings of the National Academy of Sciences》（PNAS，2017 年），以及 Lorenzo Pellegrini 等，Latent Replay for Real-Time Continual Learning（IEEE/RSJ IROS，2020 年），弹性权重固化对角费舍尔惩罚与冻结交界处潜在特征回放方法
- 麻省理工学院公开课程 MIT 6.5940《TinyML and Efficient Deep Learning Computing》（Song Han 主讲），微型机器学习硬件约束、分块推理、端侧 256 KB 内存训练与端侧编译优化体系
