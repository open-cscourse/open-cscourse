# 高效视频、三维与生成模型

在 6.3.1 至 6.3.5 中，我们围绕图像分类与语言推理系统学习了量化、剪枝、知识蒸馏、高效二维视觉骨干、神经架构搜索以及端侧微控制器学习。当智能计算的应用边界从单张二维静态图像扩展至连续视频流、自动驾驶三维物理空间以及高分辨率图像与长视频生成时，输入维度与推理迭代次数会发生质的跃迁。单张二维图像仅包含高度与宽度两个空间维，而连续视频额外引入数十至上百帧的时间维，激光雷达与多相机感知需要将表征铺展至三维立体空间，基于扩散模型的图像与视频生成更要求高维骨干网络沿噪声轨迹串行迭代数十至上百次。时空维度的叠加与多步迭代的串联，使得激活张量体积、注意力词元（token）对数量以及总乘加运算量激增一至三个数量级，成为制约多模态感知与生成大模型走向实时交互与端侧部署的核心瓶颈。本小节作为第 6 章的收官部分，综合承接 6.1.6 的生成对抗网络与扩散模型基础、6.2.6 的多模态架构以及 6.3 前五小节的模型压缩方法，系统剖析如何利用时间连续性、三维空间稀疏性以及去噪轨迹平滑性消减冗余计算。

本小节下文提及“乘加运算”（multiply-accumulate，简称 MAC）时指一次乘法与一次加法构成的基本算术单元，提及“函数求值次数”（number of function evaluations，简称 NFE）时专门指生成样本过程中调用去噪骨干网络的完整前向传播总次数；提及“主机”与“设备”时分别指负责控制调度的 CPU 主机与执行并行张量运算的图形处理器或专用 AI 加速器。本小节按照“时空感知降维—图像生成双维压缩—长视频潜空间与流式生成”的三段脉络推进，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。从时间维、三维空间维与多步迭代采样引发的算力访存量级膨胀出发，依次展开高效视频与三维空间感知、图像生成单步与步数双维加速以及时空潜空间长视频生成，收束第 6 章算法体系并衔接第 7 章软硬件执行栈。](fig/roadmap.svg){width=94%}

全节第一阶段包含前两个主题，将首先聚焦时空感知任务中的冗余消减。在高效视频理解部分，正文将分析三维卷积核引发的算力膨胀，推导时空分解卷积与零额外参数、零额外乘加的时间移位模块（temporal shift module，简称 TSM），并延伸至视频多模态大模型中的关键帧稀疏采样与相邻帧差分词元合并。随后在高效三维感知部分，正文将对比稠密三维体素的立方级显存爆炸与纯无序点集网络随机邻居搜索的高访存延迟，剖析点与体素双分支架构（Point-Voxel CNN，简称 PVCNN）兼顾锋利边缘与规整内存局部性的机制，并衔接鸟瞰图多传感器融合、子流形稀疏卷积与三维高斯泼溅实时渲染。

第二阶段包含中间两个主题，将转向高分辨率图像生成模型的空间与时间步双维压缩。在高效生成对抗与自回归图像生成部分，正文将阐述基于弹性超网与特征蒸馏的生成对抗网络压缩、面向交互式局部编辑的稀疏增量生成引擎（spatially sparse incremental generative engine，简称 SIGE），以及通过由粗到细“下一尺度预测”打破逐词元串行延迟瓶颈的视觉自回归建模（visual autoregressive modeling，简称 VAR）。在高效扩散模型部分，正文将把总延迟拆解为单步骨干耗时与总函数求值次数两个正交维度，在单步侧剖析深度压缩自编码器、线性扩散 Transformer 与时间步感知低比特量化，在步数侧梳理免训练高阶常微分方程求解器、一致性模型与合并条件双路前向的无分类器引导蒸馏。

第三阶段对应高效视频生成主题，将把时空表示压缩与多步迭代加速汇合至长视频生成系统。该部分将阐明三维因果变分自编码器如何通过 $4 \times 8 \times 8$ 时空下采样将二次方注意力开销压缩数万倍，对比全三维时空注意力、空间与时间分解注意力及三维块稀疏注意力的算力权衡，解析邻近去噪步深层特征复用缓存机理，并介绍支持实时交互的因果分块自回归扩散与键值缓存量化。

读完本小节，读者应当能够解释时间移位模块在零额外参数与零额外乘加下实现跨帧时序融合的原理，并区分离线双向移位与在线因果移位；能够阐明纯点云网络与高分辨率稠密体素网络各自的硬件访存与容量瓶颈，以及点与体素双分支架构化解矛盾的机制；能够说明局部编辑稀疏增量推理实现数值等价省算力的条件，并对比传统逐词元自回归与多尺度并行自回归的串行步数差异；能够从单步架构量化与采样步数蒸馏两个维度定量核算扩散模型加速倍率，并掌握三维因果潜空间压缩与跨步特征缓存在长视频生成中的协同收益（正文末尾附有简明参考解答，供学完对照自检）。

## 高效视频理解

视频信号由按固定帧率连续采集的二维图像序列组成。设单帧特征图尺寸为 $C \times H \times W$，输入扩展为 $T$ 帧视频片段后张量变为 $T \times C \times H \times W$。如果直接把二维卷积核 $k_h \times k_w$ 推广为同时跨越时间与空间的三维卷积核（如 C3D 与膨胀三维卷积 I3D）$k_t \times k_h \times k_w$，单层参数量膨胀为二维卷积的 $k_t$ 倍，在 $T$ 帧上的总乘加运算量更达到单帧二维网络的 $T \cdot k_t$ 倍（例如 $k_t = 3, T = 32$ 时激增近百倍），同时大容量三维特征图反复进出片外高带宽显存会迅速耗尽内存带宽。然而自然视频在时间轴上存在极强统计冗余，每秒 24 至 30 帧的相邻画面间隔仅三四十毫秒，静态背景几乎不变，前景也仅发生平滑小位移。高效视频理解的核心目标，便是在保留二维骨干紧凑参数与预训练表征的前提下低代价提取跨帧运动线索。

第一类轻量化路线是时空卷积分解，代表架构为 $R(2+1)\text{D}$。借鉴 6.3.3 的低秩分解思想，$R(2+1)\text{D}$ 将 $k_t \times k_h \times k_w$ 三维卷积拆解为串联的两步，先用 $1 \times k_h \times k_w$ 纯二维空间卷积提取单帧几何特征，紧接着施加 $k_t \times 1 \times 1$ 一维逐像素时间卷积聚合跨帧演化。时空分解在压缩参数与乘加量的同时，于空间与时间子层间多插入了一道非线性激活，使单块非线性阶数翻倍而提升了动作识别精度。

为了把额外的一维时间卷积参数与乘加开销进一步压降至零，Ji Lin 等人提出了时间移位模块（TSM）[^tsm-paper]。审视长度为 3 的一维时间卷积可以发现，其运算等价于“沿时间轴把 $t-1, t, t+1$ 帧移位对齐”加“线性加权求和”；既然紧随其后的二维卷积本身就会执行跨通道线性组合，只要在进入二维卷积前先把一小部分通道沿时间轴向前或向后平移一帧，后续二维卷积就能在零额外参数、零额外算术乘加下自动完成跨帧特征融合。TSM 与三维点体素双分支架构共同展示在下图中。

[^tsm-paper]: 时间移位模块（TSM）由 Ji Lin、Chuang Gan 与 Song Han 于 2019 年在《TSM, Temporal Shift Module for Efficient Video Understanding》（ICCV 2019）中提出，保持与二维骨干完全一致的参数量与浮点乘加量，并支持端侧毫秒级在线视频流识别。

![左图为视频零参数时间移位模块 TSM 的通道切分帧间移位与二维卷积融合机理；右图为三维点云感知中解耦逐点边缘保真与低分辨率规整邻域聚合的点与体素双分支架构 PVCNN。](fig/tsm_pvcnn.svg){width=94%}

设输入包含 $T$ 帧与 $C$ 个通道，选定折叠比例 $1 / \text{fold\_div}$（常取 $4$ 或 $8$，每次移位通道数 $\text{fold} = C / \text{fold\_div}$）。离线双向 TSM 将前 $\text{fold}$ 个通道正向移位一帧（使第 $t$ 帧填入过去 $t-1$ 帧特征，首帧空缺填零），将第二个 $\text{fold}$ 通道组反向移位一帧（填入未来 $t+1$ 帧特征，末帧空缺填零），其余主体通道保持不变。下方给出纯 Python 标准库编写的教学示意实现（完整代码与验证见配套仓库本小节目录下的 `code/spatiotemporal_gen.py` 与 `code/test.py`）。

```python
def temporal_shift_module(frames, fold_div=4, bidirectional=True):
    """沿时间轴对部分通道执行零参数局部移位，输入形状为 [T][C]。"""
    num_t, num_c = len(frames), len(frames[0])
    fold = num_c // fold_div
    out = [list(frame) for frame in frames]
    for t in range(num_t):
        for c in range(fold):
            out[t][c] = frames[t - 1][c] if t > 0 else 0.0
        if bidirectional:
            for c in range(fold, 2 * fold):
                out[t][c] = frames[t + 1][c] if t + 1 < num_t else 0.0
    return out
```

工程落地中有两项关键约束。第一，移位必须置于残差支路内部 $Y = X + \mathcal{F}(\text{TSM}(X))$ 而避开主干直连原地覆盖，使恒等跳跃分支 $X$ 完整保留当前帧全通道空间表征，残差支路专职补充时序运动并兼容二维预训练权重。第二，在自动驾驶与增强现实等实时流式场景中无法预知未来第 $t+1$ 帧，必须切换至在线单向因果模式（`bidirectional=False`），每层仅用极小先进先出缓冲区暂存上一帧前 $\text{fold}$ 个通道，新帧到达时零未来泄露、单帧级延迟即时输出。

在 6.2.6 介绍的视频多模态大模型（Video-LLM）中，视觉编码器若对 $128$ 帧视频每帧输出 $256$ 个图像块词元，总计 $32768$ 个视觉词元送入语言模型将引发沉重的二次方预填充延迟。高效视频多模态架构通过两级协同压缩化解这一瓶颈，先在帧级依据镜头切分或跨模态相关性执行关键帧稀疏采样，再在词元级计算相邻帧对应空间块的余弦相似度或像素帧差，对高相似度静态背景块执行跨帧动态词元合并或剪枝，仅保留首帧完整基准背景与后续运动前景增量词元，常能削减七成以上视觉词元而不损问答精度。

## 高效三维感知

自动驾驶、具身机器人与空间计算需要直接感知真实三维几何世界。激光雷达与深度相机采集的原始数据是散落在连续三维空间中的数万至数十万个表面反射点，主流三维数据表示的内存复杂度与硬件执行特征对比如下表所示。

| 三维表示形式 | 核心数学结构 | 空间复杂度与几何保真度 | 加速器硬件访存与执行特征 |
|---|---|---|---|
| 稠密三维体素网格 | 规则张量 $V \times V \times V \times C$ | 复杂度 $O(V^3)$ 立方级膨胀，粗网格存在量化损失 | 地址连续规整，可直接调用高吞吐三维卷积核 |
| 无序三维点云集合 | 集合 $\{(p_i, f_i)\}_{i=1}^N$ | 复杂度 $O(N)$ 随有效点数线性增长，零量化损失 | 逐点独立变换访存连续，动态近邻搜索引发随机访存 |
| 鸟瞰图二维投影 | 俯视网格 $H_{\text{BEV}} \times W_{\text{BEV}} \times C$ | 折叠高度维降至平面复杂度，对齐车辆地面规划 | 完全复用高效二维卷积与窗口注意力，多源融合紧凑 |
| 显式三维高斯椭球 | 带协方差与不透明度的三维高斯集合 | 复杂表面自适应加密、空白空气区零存储开销 | 免除逐光线神经网络求值，基于屏幕图块光栅化超百帧渲染 |

审视前两类基础表示可见早期三维感知的两难困境。若采用稠密三维体素（voxel）网格，分辨率 $V$ 从 $32$ 提升至 $256$ 时体素总数按立方律从 $3.28 \times 10^4$ 暴增至 $1.68 \times 10^7$，显存迅速耗尽，且物体外表面薄壳之外逾九成体素都是全零空气，稠密卷积算力严重浪费。若改用以 PointNet++ 与 DGCNN 为代表的纯点集网络，虽将存储压至 $O(N)$ 且保留精确浮点坐标，却受困于片外显存带宽墙——无序点列表中空间相邻点的物理内存地址随机散布，每次提取局部邻域都必须执行球查询或 $k$ 近邻搜索定位邻居索引，再跨全局显存执行非合并随机抓取（random gather），实测随机访存与近邻搜索耗时往往占整网延迟的八成以上。

为兼顾点的几何精度与体素的规整访存，Zhijian Liu 等人提出了前图右侧所示的点与体素双分支卷积架构（PVCNN）[^pvcnn-paper]。PVCNN 将高频边缘保真与局部邻域聚合解耦至两条并行支路。上方细粒度点分支完全不做跨点邻居查找，仅运行共享权重的逐点多层感知机，硬件沿数组顺序连续合并读写显存（复杂度 $O(N)$），无损保留锋利几何边界；下方粗粒度体素分支只需提取低频邻域上下文，因而采用 $16^3$ 或 $32^3$ 极低分辨率网格，在极小内存下运行缓存友好的规整三维卷积，再经三线性插值平滑反体素化回原始点坐标并与点分支相加融合，以数分之一显存收获数倍实测加速。

[^pvcnn-paper]: 点与体素卷积（PVCNN）由 Zhijian Liu、Haotian Tang、Yujun Lin 与 Song Han 于 2019 年在《Point-Voxel CNN for Efficient 3D Deep Learning》（NeurIPS 2019）中提出，揭示了纯点集三维网络的随机访存瓶颈，确立了逐点多层感知机加低分辨率体素卷积的协同感知范式。

面向车载环视多相机与激光雷达协同系统，鸟瞰图（bird's-eye-view，简称 BEV）架构（如 BEVFusion）将多视角图像视锥特征与点云特征沿垂直高度轴池化压缩至统一的二维俯视网格，使后续检测分割完全复用高效二维算子。若高精激光雷达分割必须保留高分辨率三维网格（如 $512^3$），则采用子流形稀疏三维卷积（submanifold sparse convolution），仅用哈希表记录非空活跃体素并在原非空站点处激活输出以防多层稀疏膨胀；其建立输入输出偏移规则表与收集散布核函数的底层硬件实现将在 7.4.7 详述。而在三维新视角合成中，三维高斯泼溅（3D Gaussian Splatting，简称 3DGS）以数百万个显式各向异性三维高斯椭球取代了神经辐射场（NeRF）每像素沿视线采样上百点的多层感知机高频求值[^3dgs-paper]，渲染时直接投影至屏幕划分为 $16 \times 16$ 图块并在片上共享内存按深度排序解析混合，将高清渲染帧率从不足 1 帧每秒推升至逾 100 帧每秒。

[^3dgs-paper]: 三维高斯泼溅（3DGS）由 Bernhard Kerbl、Georgios Kopanas、Thomas Leimkühler 与 George Drettakis 于 2023 年在《3D Gaussian Splatting for Real-Time Radiance Field Rendering》（SIGGRAPH 2023）中提出，以显式三维高斯原语与图块可微光栅化实现了照片级三维场景实时渲染。

## 高效 GAN 与自回归图像生成

转向视觉内容生成任务，高分辨率解码器必须逐层上采样输出 $512 \times 512$ 乃至 $1024 \times 1024$ 像素特征图，单次前向乘加量常达数十至上百吉次，比轻量分类网络高出两到三个数量级。对生成对抗网络（GAN）直接套用通道剪枝极易打破生成器与判别器脆弱的极小极大博弈平衡而诱发模式坍塌。高效 GAN 压缩框架（GAN Compression 与 Anycost GAN）结合 6.3.4 的一次训练全能弹性超网与 6.3.2 的中间层特征知识蒸馏，由预训练大教师生成器提供稳定的中间特征与伪标签监督多种通道宽度共享权重的学生超网，并配合可微数据增强（DiffAugment）抑制判别器过拟合，将生成器乘加量压缩 9 至 20 倍且支持交互预览时调用窄子网、定稿时调用全宽子网。

在画布局部重绘与交互式草图编辑中，用户单次落笔修改的区域往往不足全图面积的百分之十，其余背景完全未变；朴素引擎每次重算整张高清图造成极大浪费。Muyang Li 等人提出的空间稀疏增量生成引擎（SIGE）[^sige-paper]利用卷积与线性算子的加法分配律消除了静态背景重算，机理如后图上半部分所示。

[^sige-paper]: 空间稀疏增量生成引擎（SIGE）由 Muyang Li、Ji Lin、Chenlin Meng、Stefano Ermon、Song Han 与 Jun-Yan Zhu 于 2022 年在《Efficient Spatially Sparse Inference for Conditional GANs and Diffusion Models》（NeurIPS 2022）中提出，通过分块提取非零编辑差分执行紧凑稀疏算子并累加回原缓存，大幅加速了生成对抗网络与扩散模型的局部编辑。

![图像生成模型的双维加速机理。上半部分展示单步空间计算压缩中的局部编辑稀疏增量推理 SIGE，仅提取非零编辑差分活跃块执行紧凑算子并累加回原图缓存；下半部分展示采样步数与无分类器引导蒸馏压缩，将 50 步双路 100 次骨干求值压降至单路 1 至 4 次求值。](fig/gen_dual_accel.svg){width=94%}

设原图在某卷积层的输入与已缓存输出分别为 $X_{\text{orig}}$ 与 $Y_{\text{orig}} = W * X_{\text{orig}} + b$，局部编辑后新输入为 $X_{\text{edit}}$。记输入差分为 $\Delta X = X_{\text{edit}} - X_{\text{orig}}$，由线性算子分配律（偏置 $b$ 已含于 $Y_{\text{orig}}$ 内无需重加）可得

$$Y_{\text{edit}} = W * X_{\text{edit}} + b = Y_{\text{orig}} + W * \Delta X$$

SIGE 将特征图划分为规整小分块，仅挑出扩展感受野（含卷积核外扩光环）内存在非零差分元素的活跃分块，用收集核函数打包成紧凑小批次执行稠密卷积算出增量 $\Delta Y$，再散布累加回原缓存输出，对紧随其后的逐点激活直接作用在还原后的活跃块上。一维三点卷积下的稀疏增量更新教学示意实现如下所示（完整代码见 `code/spatiotemporal_gen.py`）。

```python
def sige_sparse_conv1d_update(orig_x, edited_x, kernel, cached_out, block_size=4, eps=1e-9):
    """仅对包含非零编辑差分的活跃空间分块执行增量卷积并累加回原缓存特征。"""
    n = len(orig_x)
    diff_x = [b - a for a, b in zip(orig_x, edited_x)]
    out = list(cached_out)
    active_blocks, active_macs = 0, 0
    for start in range(0, n, block_size):
        end = min(n, start + block_size)
        if any(abs(diff_x[idx]) > eps for idx in range(max(0, start - 1), min(n, end + 1))):
            active_blocks += 1
            for i in range(start, end):
                dl = diff_x[i - 1] if i > 0 else 0.0
                dr = diff_x[i + 1] if i + 1 < n else 0.0
                out[i] += kernel[0] * dl + kernel[1] * diff_x[i] + kernel[2] * dr
                active_macs += 3
    return out, active_blocks, round(1.0 - active_macs / (3 * n), 4)
```

在基于向量量化自编码器（VQ-VAE / VQGAN）离散图像词元的自回归生成路线中，传统方法按从左到右、从上到下的光栅扫描顺序将 $16 \times 16$ 或 $32 \times 32$ 二维词元网格拉平逐个预测，必须串行运行 $256$ 至 $1024$ 步大模型解码，硬件并行利用率极低。双向掩码并行解码（MaskGIT）虽能在 8 至 16 步内按置信度分批填满全图，但因放弃单向因果掩码而无法复用键值缓存（KV cache）。Keyu Tian 等人提出的视觉自回归建模（VAR）[^var-paper]将生成顺序重构为由粗到细的“下一尺度预测”（next-scale prediction），把图像表示为分辨率逐级递增的 $K$ 张残差离散词元图 $(r_1, \dots, r_K)$（如边长从 $1 \times 1$ 递增至 $16 \times 16$，共约 10 级）。尺度内部开放双向注意力并在单步前向内一次性并行预测整张 $h_k \times h_k$ 尺度图全部词元，不同尺度间保持严格单向因果以全程复用历史键值缓存。下方 `var_multiscale_schedule` 函数对比了两者的串行步数（完整代码见 `code/spatiotemporal_gen.py`）。

[^var-paper]: 视觉自回归建模（VAR）由 Keyu Tian、Yi Jiang、Zehuan Yuan、Bingyue Peng 与 Liwei Wang 于 2024 年在《Visual Autoregressive Modeling, Scalable Image Generation via Next-Scale Prediction》（NeurIPS 2024）中提出，以由粗到细的下一尺度并行预测将图像自回归串行步数压缩数十倍并保留键值缓存复用。

```python
def var_multiscale_schedule(scales):
    """对比由粗到细多尺度下一尺度并行解码与传统逐词元光栅扫描的串行步数。"""
    serial_steps_var = len(scales)
    total_multiscale_tokens = sum(s * s for s in scales)
    final_grid_tokens = scales[-1] * scales[-1]
    return {
        "var_steps": serial_steps_var,
        "raster_steps": final_grid_tokens,
        "var_total_tokens": total_multiscale_tokens,
        "step_reduction": round(final_grid_tokens / serial_steps_var, 2),
    }
```

对 9 级尺度 `(1, 2, 3, 4, 6, 8, 10, 13, 16)` 核算，串行模型调用步数从光栅扫描的 $256$ 步锐减至 $9$ 步（步数缩减 $28.44$ 倍）；结合连续潜向量与轻量扩散头的混合自回归架构（如 MAR 与 HART）更进一步消除了离散码本量化误差。

## 高效扩散模型

作为当前高保真视觉生成的核心底座，扩散模型与流匹配模型从标准高斯噪声出发逐步迭代还原干净样本（原理见 6.1.6）。扩散推理延迟高昂的根源在于函数求值次数 $N_{\text{NFE}}$ 与单步骨干耗时 $T_{\text{step}}$ 的乘积效应，满足

$$T_{\text{total}} \approx N_{\text{NFE}} \times T_{\text{step}}$$

即便确定性采样器 DDIM 将迭代从 $1000$ 步降至 $50$ 步，一旦启用提升图文对齐必不可少的无分类器引导（classifier-free guidance，简称 CFG），每个时间步 $t$ 都必须同时运行带文本条件 $c$ 与空条件 $\varnothing$ 的双路前向传播，按引导强度 $w > 1$ 线性外推合成预测噪声

$$\tilde{\epsilon}_\theta(x_t, t, c) = \epsilon_\theta(x_t, t, \varnothing) + w \cdot \big(\epsilon_\theta(x_t, t, c) - \epsilon_\theta(x_t, t, \varnothing)\big)$$

致使 $50$ 个采样步耗费 $N_{\text{NFE}} = 100$ 次高维骨干求值。高效扩散算法围绕压缩单步耗时 $T_{\text{step}}$ 与压缩求值次数 $N_{\text{NFE}}$ 双管齐下。

在压缩单步耗时 $T_{\text{step}}$ 侧，系统沿四个层次协同轻量化。第一是深度压缩自编码器（DC-AE），针对传统 $8$ 倍下采样 VAE 在 $1024 \times 1024$ 图像上仍残留 $4096$ 个词元的瓶颈，引入残差空间到通道恒等捷径避免深层下采样信息坍塌，将空间压缩倍率推升至 $32$ 至 $64$ 倍，使扩散 Transformer（DiT）处理的潜词元数骤降至 $256$ 至 $64$ 个。第二是线性扩散 Transformer（如 Sana），以 $O(N)$ 核函数线性注意力配合深度卷积前馈网络替代二次方注意力。第三是跨时间步泰勒重要性结构化剪枝与前述 SIGE 局部稀疏更新。第四是时间步感知低比特量化，由于去噪骨干在全部时间步共享权重，而输入 $x_t$ 从纯白噪声演化至清晰特征时各层激活分布剧烈漂移，单步静态校准会引发严重失真；Q-Diffusion 通过跨时间步均匀抽样校准集与跳跃拼接双路独立缩放因子稳住 8 比特与 4 比特精度，面向百亿参数 DiT 的 SVDQuant[^svdquant-paper]则在通道平滑后从权重中剥离出秩仅为 $32$ 的 16 比特低秩高精度旁路 $L_1 L_2$ 专门吸收离群值，使残差主矩阵 $W - L_1 L_2$ 数值紧致均匀地运行在硬件 4 比特（INT4 / FP4）张量核上，节省逾三倍显存并提速三倍以上。

[^svdquant-paper]: SVDQuant 由 Muyang Li、Yujun Lin、Zhekai Zhang 等人于 2024 年在《SVDQuant, Absorbing Outliers by Low-Rank Components for 4-Bit Diffusion Models》（ICLR 2025）中提出，借助轻量低秩分支吸收离群值实现了大型扩散 Transformer 的无损级 4 比特权重与激活同步量化。

在压缩总求值次数 $N_{\text{NFE}}$ 侧（见前图下半部分），第一条免重训路线是高阶常微分方程快速求解器。随机反向扩散存在边际分布等价的确定性概率流常微分方程（PF-ODE），Cheng Lu 等人提出的 DPM-Solver 利用该方程右端由精确线性漂移项与非线性神经网络项组成的半线性（semi-linear）结构[^dpmsolver-paper]，通过指数积分器直接求出线性项解析积分，仅对以对数信噪比换元后的平滑非线性项作二阶或三阶泰勒展开，零重训即可将采样压至 10 至 20 步。第二条路线结合无分类器引导蒸馏与轨迹分布蒸馏冲击 1 至 4 步实时生成——引导蒸馏先把引导强度 $w$ 编码为条件向量注入学生网络，用单次前向直接拟合双路 CFG 外推输出，立省一半求值次数；随后通过多轮步长折半的渐进蒸馏、强制同一 PF-ODE 轨迹任意时刻点一步直映干净起点 $f_\theta(x_t, t) = x_0$ 的一致性模型（consistency models）[^cm-paper]，或者引入得分分布散度与对抗损失消除一步回归模糊伪影的分布匹配蒸馏（DMD / ADD），将原本 50 步双路 100 NFE 压缩至单路 1 至 4 NFE。此外，超高分辨率多卡延迟敏感场景还可采用分块并行扩散推理（DistriFusion），将空间特征图切块分派至多卡并异步复用相邻去噪步高度相似的上一时刻跨卡键值缓存，把通信开销隐藏于矩阵计算之内。

[^dpmsolver-paper]: DPM-Solver 由 Cheng Lu、Yuhao Zhou、Fan Bao、Jianfei Chen、Chongxuan Li 与 Jun Zhu 于 2022 年在《DPM-Solver, A Fast ODE Solver for Diffusion Probabilistic Model Sampling in Around 10 Steps》（NeurIPS 2022）中提出，利用半线性结构指数积分器实现了免训练十步级扩散快速采样。

[^cm-paper]: 一致性模型（Consistency Models）由 Yang Song、Prafulla Dhariwal、Mark Chen 与 Ilya Sutskever 于 2023 年在《Consistency Models》（ICML 2023）中提出，通过强制概率流轨迹自洽映射至干净起点确立了一步至数步生成的蒸馏与独立训练框架。

## 高效视频生成

当扩散生成迈向高清连续长视频（如 Sora、CogVideoX、HunyuanVideo 与 Wan 等视频 DiT 架构）时，算力挑战达到顶峰。生成一段 5 秒 24 帧（取 $121$ 帧）、分辨率 $720 \times 1280$ 的视频，若仅做二维 $8 \times 8$ 空间压缩与 $2 \times 2$ 切块，潜词元数仍逾 $4.35 \times 10^5$ 个，单层二次方自注意力交互对数高达 $1.9 \times 10^{11}$ 量级且需迭代数十步。现代高效视频生成系统通过下图所示的四级协同流水线将开销拉回实用算力边界。

![现代高效视频扩散生成流水线。先经三维因果 VAE 完成 256 倍时空潜词元降维，再在视频 DiT 主干内结合时空稀疏注意力与邻近去噪步深层残差复用缓存削减去噪开销，最后依托因果分块自回归扩散与键值缓存量化实现低首帧延迟流式长视频输出。](fig/video_gen_pipeline.svg){width=94%}

第一级基石是联合压缩时间与空间的三维因果变分自编码器（3D Causal VAE），在空间高宽各下采样 $8 \times 8$ 倍的同时沿时间轴下采样 $4$ 倍，达成 $4 \times 8 \times 8 = 256$ 倍时空体积压缩。其结构遵循两项准则，其一是首帧独立编码，输入 $1 + 4k$ 帧时第 0 帧单独映射为 1 个潜帧、后续每 4 帧合为 1 个潜帧（共 $T_{\text{lat}} = 1 + (T - 1)/4$ 潜帧），使静止单图与视频共享同一潜空间以便图文视频混合预训练；其二是时间维全部采用只看历史帧的因果卷积，消除时间块拼接闪烁并允许流式提前解码。

第二级是视频 DiT 主干内的注意力拓扑轻量化。设潜帧数为 $T_{\text{lat}}$、单帧空间词元数为 $S_{\text{lat}}$，全三维稠密注意力对大运动耦合最强但复杂度达 $(T_{\text{lat}} S_{\text{lat}})^2$；空间与时间分解注意力交替在同帧内 $S_{\text{lat}}$ 词元与跨帧同坐标 $T_{\text{lat}}$ 词元间计算，复杂度降为 $T_{\text{lat}} S_{\text{lat}}^2 + S_{\text{lat}} T_{\text{lat}}^2$。下方 `video_vae_attention_budget` 函数定量核算了这两级降维的缩减倍数（完整代码见 `code/spatiotemporal_gen.py`）。

```python
def video_vae_attention_budget(num_frames, height, width, vae_t=4, vae_hw=8, patch_hw=2):
    """核算三维因果 VAE 时空压缩与时空分解注意力带来的词元数及词元对缩减倍数。"""
    raw_tokens = num_frames * (height // patch_hw) * (width // patch_hw)
    t_lat = 1 + (num_frames - 1) // vae_t
    s_lat = (height // (vae_hw * patch_hw)) * (width // (vae_hw * patch_hw))
    lat_tokens = t_lat * s_lat
    full_3d_pairs = lat_tokens * lat_tokens
    factorized_pairs = t_lat * (s_lat * s_lat) + s_lat * (t_lat * t_lat)
    return {
        "raw_tokens": raw_tokens,
        "lat_tokens": lat_tokens,
        "token_compression": round(raw_tokens / lat_tokens, 2),
        "vae_attn_reduction": round((raw_tokens * raw_tokens) / full_3d_pairs, 1),
        "factorized_saving": round(full_3d_pairs / factorized_pairs, 2),
    }
```

在 65 帧 $512 \times 512$ 视频上，三维因果 VAE 将潜词元压至 $17408$ 个、全三维注意力词元对缩减 $59881$ 倍，时空分解注意力可再省 $16.72$ 倍；前沿架构还常采用对齐硬件 FlashAttention 块尺寸的三维滑动分块稀疏注意力（如 STA）或线性注意力，跳过七成以上远距近零块以兼顾全三维大运动质量与核函数实测加速。

第三级是免训练跨去噪步深层特征复用缓存。视频 DiT 深层残差在去噪首尾阶段剧烈变化以确定构图与精修边缘，而在中段平缓区相邻步特征高度相似。相较固定步长跳过的 DeepCache，自适应缓存 TeaCache[^teacache-paper]利用入口经时间步调制后的轻量输入特征相对 L1 漂移与深层输出误差之间的强单调相关性，在累积漂移未达阈值 $\tau$ 时直接跳过数十层深层 DiT 复用上一基准步缓存残差，仅在超阈值时刷新，如下方 `adaptive_step_cache_denoise` 函数所示（完整代码见 `code/spatiotemporal_gen.py`）。

[^teacache-paper]: TeaCache 由 Feng Liu、Shihao Zhang、Xiaofeng Wang 等人于 2024 年在《Timestep Embedding Tells, It's Time to Cache for Video Diffusion Model》（CVPR 2025）中提出，凭时间步调制输入漂移自适应复用深层特征，在视频 DiT 上实现约 1.6 至 2.5 倍免训练加速。

```python
def adaptive_step_cache_denoise(x_init, mod_inputs, deep_block_fn, rel_thresh=0.08):
    """依据邻近去噪步调制输入的累积相对漂移，动态复用或刷新深层残差特征缓存。"""
    x, cached_res, accum_drift, executed = list(x_init), None, 0.0, 0
    for step, cur_mod in enumerate(mod_inputs):
        if step > 0:
            prev = mod_inputs[step - 1]
            num = sum(abs(a - b) for a, b in zip(cur_mod, prev))
            accum_drift += num / (sum(abs(b) for b in prev) + 1e-12)
        if cached_res is None or accum_drift >= rel_thresh:
            cached_res = deep_block_fn(x, cur_mod)
            accum_drift, executed = 0.0, executed + 1
        x = [u + r for u, r in zip(x, cached_res)]
    skipped = len(mod_inputs) - executed
    return x, executed, skipped, round(len(mod_inputs) / executed, 3)
```

第四级面向游戏世界模拟与具身交互等分钟级流式视频生成，针对双向全片扩散必须等全片去噪结束才能输出首帧的死结，Diffusion Forcing 与 CausVid 等架构将视频切分为小潜帧块，块内双向注意力、块间施加单向时间因果掩码，并用多步双向教师蒸馏出 2 至 4 步去噪的因果学生模型；推理时首块去噪完成即刻经三维因果 VAE 流式解码实现亚秒级首帧响应，同时将历史视频块键值张量压缩为 8 比特或 4 比特量化键值缓存以支撑每秒 20 帧以上的持续交互生成。

至此，第 6 章完成了从深度学习基础（6.1）、大模型与基础模型（6.2）到模型压缩与高效多模态生成（6.3）的完整算法版图。回顾整个 6.3 节可以看到，无论是 4 比特低秩混合量化、点体素与局部编辑分块稀疏，还是视频三维块稀疏注意力，纸面上的理论乘加缩减唯有与底层矩阵张量核、编译图优化以及免随机访存的高性能核函数深度咬合才能转化为真实物理加速；紧接着的第 7 章“智能计算的软硬件栈”将正式深入加速器硬件、框架编译器与核函数优化的系统底层，揭示上述高效算法在物理算力底座上的执行之道。

## 本节核心问题参考解答

对应开篇学习目标中的四组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于时间移位模块 TSM 的零开销时序融合及离线与在线差异，TSM 在进入二维卷积前将小部分通道（如八分之一）沿时间轴平移一帧，借用后续二维卷积原有的跨通道线性组合在零额外参数、零额外乘加下融合相邻帧特征，并置于残差支路内以保留主干单帧空间表征。离线模式向过去（$t-1$）和未来（$t+1$）双向移位获取完整上下文；在线流式模式严守实时因果性，仅单向移入缓存的上一帧（$t-1$）通道，实现零未来信息泄露与单帧级低延迟。

关于三维点云与体素感知的硬件瓶颈及 PVCNN 双分支机制，高分辨率稠密体素的显存与算力随分辨率呈 $O(V^3)$ 立方爆炸且大量浪费于空白空气区；纯点集网络虽将存储降至 $O(N)$，但动态近邻搜索与跨点随机特征抓取引发严重非合并访存，访存耗时占比超八成。PVCNN 令细粒度点分支仅运行无邻居查找的逐点多层感知机，保证 $O(N)$ 连续合并访存并保留锋利边缘；令粗粒度体素分支在 $16^3$ 或 $32^3$ 低分辨率网格上运行规整三维卷积聚合邻域上下文，再经三线性插值反体素化与点分支相加融合。

关于局部编辑稀疏增量推理 SIGE 的等价条件及多尺度自回归 VAR 的步数优势，SIGE 依据线性算子分配律 $W * X_{\text{edit}} + b = Y_{\text{orig}} + W * (X_{\text{edit}} - X_{\text{orig}})$ 预存原图激活并划分空间分块，仅收集扩展感受野内非零差分活跃块紧凑计算增量并散布累加回缓存，在线性层实现零误差等价且按编辑面积比例省算力。传统光栅扫描逐词元串行解码需 $H \times W$（如 $256$）步；VAR 改按由粗到细“下一尺度预测”，尺度间维持单向因果复用键值缓存、同尺度内整图词元单步并行生成，将串行步数骤降至尺度级数 $K \approx 10$ 步。

关于扩散模型双维加速与长视频生成协同优化，扩散总延迟由求值次数 $N_{\text{NFE}}$ 与单步耗时 $T_{\text{step}}$ 相乘决定。单步侧依托深度压缩自编码器缩减潜词元，并用 SVDQuant 以低秩旁路吸收离群值实现 4 比特张量核加速；步数侧用免训练指数积分求解器 DPM-Solver 压至 10 至 20 步，再借引导蒸馏合并双路 CFG 前向并配合一致性或分布匹配蒸馏将 100 NFE 压至单路 1 至 4 NFE。长视频生成先经首帧独立的三维因果 VAE 完成 $4 \times 8 \times 8$ 体积压缩（潜词元降约 256 倍、全注意力词元对降近 6 万倍），再叠加时空分解或三维块稀疏注意力、基于调制输入漂移的跨步残差复用缓存（TeaCache）以及因果分块自回归扩散与键值缓存量化，实现高效高清与实时流式视频生成。

## 参考来源

- Ji Lin、Chuang Gan 与 Song Han，TSM, Temporal Shift Module for Efficient Video Understanding，《Proceedings of the IEEE/CVF International Conference on Computer Vision》（ICCV，2019 年），零额外参数与零额外乘加的残差时间移位模块及在线单向因果视频流推理
- Zhijian Liu、Haotian Tang、Yujun Lin 与 Song Han，Point-Voxel CNN for Efficient 3D Deep Learning，《Advances in Neural Information Processing Systems》（NeurIPS，2019 年），三维点集网络随机访存瓶颈剖析与点体素双分支协同感知架构
- Muyang Li、Ji Lin、Chenlin Meng、Stefano Ermon、Song Han 与 Jun-Yan Zhu，Efficient Spatially Sparse Inference for Conditional GANs and Diffusion Models，《Advances in Neural Information Processing Systems》（NeurIPS，2022 年），面向交互式局部图像编辑的分块差分收集与散布累加稀疏增量生成引擎 SIGE
- Cheng Lu、Yuhao Zhou、Fan Bao、Jianfei Chen、Chongxuan Li 与 Jun Zhu，DPM-Solver, A Fast ODE Solver for Diffusion Probabilistic Model Sampling in Around 10 Steps，《Advances in Neural Information Processing Systems》（NeurIPS，2022 年），扩散概率流常微分方程半线性结构与高阶指数积分快速采样器
- Yang Song、Prafulla Dhariwal、Mark Chen 与 Ilya Sutskever，Consistency Models，《Proceedings of the 40th International Conference on Machine Learning》（ICML，2023 年），概率流轨迹自洽映射与一步至数步快速生成模型
- Keyu Tian、Yi Jiang、Zehuan Yuan、Bingyue Peng 与 Liwei Wang，Visual Autoregressive Modeling, Scalable Image Generation via Next-Scale Prediction，《Advances in Neural Information Processing Systems》（NeurIPS，2024 年），由粗到细下一尺度并行预测的视觉自回归图像生成架构 VAR
- 麻省理工学院公开课程 MIT 6.5940《TinyML and Efficient Deep Learning Computing》（Song Han 主讲，2023 至 2024 年秋季讲义），高效视频理解、三维点云体素加速、生成对抗网络压缩与扩散模型量化蒸馏体系
