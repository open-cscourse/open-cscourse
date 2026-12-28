# 生成模型与隐式模型

在 6.1.1 至 6.1.5 中，从线性分类器、多层感知机到卷积神经网络、循环神经网络与图神经网络，模型的训练目标大多聚焦于判别式学习（discriminative learning），即在给定输入样本 $x$ 的前提下预测离散类别或连续标量标签的条件概率分布 $p(y \mid x)$。与此同时，这些网络在计算结构上均采用显式前向展开范式，将输入张量依次送入预先固定层数的算子序列，依靠自动微分框架完整暂存每一层的中间激活值以执行反向传播（见 6.1.2）。然而，现代智能计算面临两类超越上述经典设定的核心诉求。第一类诉求是从理解既有数据迈向创造全新高维内容，要求模型直接刻画高维观测空间自身的概率分布 $p(x)$ 或条件生成分布 $p(x \mid c)$，并从中高效采样出逼真且多样的图像、音频、三维资产或离散符号序列。第二类诉求是突破固定深度计算图与线性增长激活显存的束缚，将神经网络层的输出隐式定义为非线性均衡方程的不动点或带约束凸规划问题的最优解。本小节作为 6.1“深度学习基础”的收官小节，沿着从高维分布生成到隐式均衡求导的脉络系统展开，整体逻辑结构如下图所示。

![本小节的逻辑结构导图。从条件判别建模向高维数据分布生成与隐式方程求导拓展的双重需求出发，依次剖析变分下界与生成对抗博弈、去噪扩散与直线流匹配、潜空间可控生成谱系以及深度均衡层与可微凸优化。](fig/roadmap.svg){width=94%}

全节第一部分将首先对比判别建模与生成建模的积分约束差异，阐明高维配分函数难解这一核心挑战，梳理自回归分解、变分自编码器、生成对抗网络与扩散流匹配四大生成家族的机制版图，随后推导变分自编码器的证据下界目标与重参数化梯度估计，并剖析生成对抗网络的极小极大博弈均衡、判别器饱和与模式坍塌成因，以及瓦瑟斯坦距离与梯度惩罚改进。

单一前向映射要在一步之内将高斯噪声折叠为复杂多峰数据流形面临很大优化阻力，第二部分将转向多步微扰逆过程的去噪扩散概率模型。该部分将利用高斯可加性推导前向马尔可夫链任意时刻的闭式加噪公式，结合条件高斯后验将变分下界化简为预测所加噪声的均方误差目标，阐明噪声预测与数据对数密度梯度（分数函数）的等价性并给出反向去噪采样迭代式。

建立扩散概率框架后，第三部分将串联采样加速、直线流匹配与可控生成前沿。该部分将介绍确定性非马尔可夫采样与拉直传输路径的流匹配常微分方程，讲解兼顾高分辨率效率与语义控制的潜空间扩散和无分类器引导，对比自回归序列生成、掩码离散扩散与连续潜空间扩散的适用边界，并简要综述图像编辑、三维生成与语音合成应用。

第四部分将打破“网络层必须显式展开固定步数计算图”的定式，探讨隐式深度学习层与可微优化。该部分将以神经常微分方程与深度均衡模型为例，把层输出定义为不动点方程 $z^\star = f_\theta(z^\star, x)$ 的根，利用隐函数定理推导仅在平衡点处求解一次线性方程组的常数级 $O(1)$ 激活显存反向求导公式，最后介绍对最优性条件求导的可微凸优化层，收束 6.1 全节并引出 6.2“大模型算法”。

读完本小节，读者应当能够阐明高维生成建模相比判别建模面临的配分函数难解挑战，推导变分自编码器的证据下界与重参数化求导原理；能够写出生成对抗网络的极小极大博弈目标，解释判别器饱和与模式坍塌的数学成因以及瓦瑟斯坦距离梯度惩罚的改进机理；能够推导去噪扩散模型的前向任意步闭式加噪公式、噪声预测训练目标与无分类器引导采样步，并说明流匹配相比传统扩散在传输轨迹上的结构优势；能够运用隐函数定理推导深度均衡层在不动点处的常数显存反向求导公式，并理解可微凸优化层的端到端求导思路（正文末尾附有简明参考解答，供学完对照自检）。

## 从判别建模到深度生成谱系与变分自编码器

理解深度生成模型的设计哲学，起点在于对比判别模型与生成模型的归一化积分复杂度。在图像分类等判别任务中，输入 $x \in \mathbb{R}^D$（如 $256 \times 256 \times 3$ 图像，$D = 196608$）作为已知条件给出，标签 $y \in \{1, \dots, K\}$ 取自有限集合；网络输出打分向量 $s_\theta(x)$ 后只需做 $K$ 项 Softmax 求和 $Z(x) = \sum_{k=1}^K \exp(s_{\theta, k}(x))$ 即可得到合法条件分布 $p_\theta(y \mid x)$。相比之下，生成建模要求参数化高维样本空间 $\mathbb{R}^D$ 上的密度 $p_\theta(x)$。若沿用能量函数令 $p_\theta(x) = \frac{1}{Z_\theta} \exp(-E_\theta(x))$，为保证全空间积分为 $1$，归一化配分函数（partition function）必须定义为高维积分

$$Z_\theta = \int_{\mathbb{R}^D} \exp(-E_\theta(x)) \, \mathrm{d}x$$

由于参数 $\theta$ 位于积分号内，计算对数似然梯度 $\nabla_\theta \ln p_\theta(x) = -\nabla_\theta E_\theta(x) - \nabla_\theta \ln Z_\theta$ 需要在近二十万维连续空间中估值该积分，网格积分复杂度随维度 $D$ 指数爆炸而不可行。

围绕如何规避高维配分函数难解性，现代深度生成模型分化出四条主流路线，其概率机制与特性对比如下图所示。第一条是自回归生成模型（autoregressive generative model），按概率链式法则分解为 $p_\theta(x) = \prod_{i=1}^D p_\theta(x_i \mid x_1, \dots, x_{i-1})$，每步分母退化为单维词表或通道上的易解求和（6.1.5 循环语言模型与 6.2.1 自回归 Transformer 均属此类），似然精确且模式覆盖完整，代价是采样须串行推进 $D$ 步。第二条是变分自编码器（variational autoencoder，简称 VAE）[^vae-origin]，引入低维潜变量（latent variable）并最大化对数似然变分下界实现稳定一步解码。第三条是生成对抗网络（generative adversarial network，简称 GAN），放弃显式密度求值，借双网络博弈换取一步快速采样与锐利细节。第四条是去噪扩散与流匹配模型（diffusion and flow matching models），通过多步加噪与反向向量场传输将分布变换拆解为简单局部回归问题，兼顾高保真度与完整模式覆盖。

[^vae-origin]: 变分自编码器与重参数化梯度估计器由 Diederik P. Kingma 与 Max Welling 于 2014 年（《Auto-Encoding Variational Bayes》，ICLR）以及 Danilo Jimenez Rezende、Shakir Mohamed 与 Daan Wierstra 同年独立提出，奠定了现代深度潜变量模型摊销变分推断的数学框架。

![四大深度生成建模范式的概率机制与特性对比版图。自回归模型与变分自编码器属于显式似然驱动家族，分别依靠链式分解与变分下界优化对数似然；生成对抗网络与扩散流匹配模型绕开显式积分配分函数，分别通过双网络博弈与多步向量场传输将高斯噪声映射为真实样本。](fig/gen_taxonomy.svg){width=94%}

变分自编码器作为显式潜变量模型的基石，假设高维观测样本 $x \in \mathbb{R}^D$ 由低维连续潜变量 $z \in \mathbb{R}^d$（通常 $d \ll D$，例如代表物体姿态、光照、笔画粗细等底层语义因子）控制生成。先验分布取标准多元高斯分布 $p(z) = \mathcal{N}(z; 0, I)$，解码器（生成网络）将给定 $z$ 下的条件似然参数化为易算的高斯或伯努利分布 $p_\theta(x \mid z)$。虽然单次条件似然极易求值，但边际似然 $p_\theta(x) = \int p_\theta(x \mid z) p(z) \, \mathrm{d}z$ 依然需要对全部潜变量积分，真实的后验分布 $p_\theta(z \mid x) = p_\theta(x \mid z) p(z) / p_\theta(x)$ 同样因分母难解而无法直接求取。

为突破该积分瓶颈，VAE 引入一个由参数 $\phi$ 控制的识别网络（编码器）$q_\phi(z \mid x)$ 去逼近真实后验分布，这一用单个共享神经网络直接从输入样本 $x$ 预测其专属变分分布参数的策略称为摊销变分推断（amortized variational inference）。对单个样本的对数边际似然引入 $q_\phi(z \mid x)$ 并展开期望，可得恒等分解

$$\ln p_\theta(x) = \mathbb{E}_{q_\phi(z \mid x)}\!\left[\ln \frac{p_\theta(x, z)}{q_\phi(z \mid x)}\right] + D_{\text{KL}}\!\left(q_\phi(z \mid x) \parallel p_\theta(z \mid x)\right)$$

由于 Kullback-Leibler 散度（简称 KL 散度）恒满足非负性 $D_{\text{KL}}(q_\phi(z \mid x) \parallel p_\theta(z \mid x)) \ge 0$，上式右侧第一项构成了样本对数似然的严格下界，称为证据下界（evidence lower bound，简称 ELBO）。将联合分布拆写为 $p_\theta(x, z) = p_\theta(x \mid z) p(z)$，证据下界可整理为物理意义极为清晰的两项之和

$$\mathcal{L}_{\text{ELBO}}(\theta, \phi; x) = \mathbb{E}_{q_\phi(z \mid x)}\!\left[\ln p_\theta(x \mid z)\right] - D_{\text{KL}}\!\left(q_\phi(z \mid x) \parallel p(z)\right) \le \ln p_\theta(x)$$

最大化证据下界 $\mathcal{L}_{\text{ELBO}}$ 同时达成两重目标。第一项 $\mathbb{E}_{q_\phi(z \mid x)}[\ln p_\theta(x \mid z)]$ 是期望重构对数似然，驱使编码器提取出足以让解码器精确还原原始输入 $x$ 的潜空间编码；第二项 $-D_{\text{KL}}(q_\phi(z \mid x) \parallel p(z))$ 是先验正则化项，约束所有样本编码后的后验分布紧密贴合标准正态先验 $\mathcal{N}(0, I)$，防止编码器退化为孤立无序的确定性死记硬背点，保证训练完成后直接从 $z \sim \mathcal{N}(0, I)$ 采样送入解码器也能落在语义连续的有效区域内。当编码器输出对角高斯分布 $q_\phi(z \mid x) = \mathcal{N}(z; \mu_\phi(x), \operatorname{diag}(\sigma_\phi^2(x)))$ 时，它与标准正态先验之间的 KL 散度具有无需蒙特卡洛采样的解析闭式解

$$D_{\text{KL}}\!\left(\mathcal{N}(\mu, \operatorname{diag}(\sigma^2)) \parallel \mathcal{N}(0, I)\right) = \frac{1}{2} \sum_{j=1}^d \left(\mu_j^2 + \sigma_j^2 - 1 - \ln \sigma_j^2\right)$$

在端到端反向传播训练 VAE 时，重构项 $\mathbb{E}_{z \sim q_\phi(z \mid x)}[\ln p_\theta(x \mid z)]$ 内部含有一个以网络输出 $(\mu_\phi(x), \sigma_\phi(x))$ 为参数的随机采样节点 $z$。若直接从 $\mathcal{N}(\mu_\phi, \operatorname{diag}(\sigma_\phi^2))$ 抽样，梯度无法直接穿过随机算子回传给 $\phi$（改用对数导数得分估计器则方差极高）。重参数化技巧（reparameterization trick）将随机性与确定性参数变换解耦，先从无参固定分布抽取标准高斯噪声 $\epsilon \sim \mathcal{N}(0, I)$，再通过仿射变换合成潜变量

$$z = \mu_\phi(x) + \sigma_\phi(x) \odot \epsilon$$

其中 $\odot$ 表示按元素相乘。此时期望转移到与 $\phi$ 无关的 $p(\epsilon)$ 上，$\epsilon$ 在单次前反向传播中仅充当外生常数，损失关于 $\mu_\phi$ 与 $\sigma_\phi$ 的偏导即可沿普通链式法则精确求取。配套教学代码（见本小节目录 `code/gen_implicit.py` 与 `code/test.py`）实现了单维高斯潜变量的解析 KL 散度与平方重构期望 $\mathbb{E}_{z \sim \mathcal{N}(\mu, \sigma^2)}[(z - c)^2]$ 的重参数化梯度估计，核验其与精确偏导 $2(\mu - c)$ 及 $2\sigma$ 的一致性，如下所示。

```python
def vae_reparam_grad_estimate(mu, sigma, target, eps_list):
    """计算高斯先验 KL 散度，并用重参数化采样估计平方重构期望对 (mu, sigma) 的梯度。"""
    kl_div = 0.5 * (mu * mu + sigma * sigma - 1.0 - math.log(sigma * sigma))
    n = len(eps_list)
    grad_mu = 0.0
    grad_sigma = 0.0
    for eps in eps_list:
        z = mu + sigma * eps
        diff = 2.0 * (z - target)
        grad_mu += diff / n
        grad_sigma += (diff * eps) / n
    return kl_div, grad_mu, grad_sigma
```

尽管 VAE 训练稳定且潜空间连续规整，但在像素空间直接采用独立高斯似然（等价于像素均方误差）时，解码器倾向于输出多种可能高频纹理的均值折中以规避大似然惩罚，致使图像偏平滑模糊。为消除该模糊感，研究者发展出分布对抗博弈与多步迭代去噪路线。

## 生成对抗网络的博弈均衡与瓦瑟斯坦距离改进

Ian Goodfellow 等人于 2014 年提出的生成对抗网络（GAN）[^gan-origin]开辟了一条完全绕开显式密度公式与变分近似的隐式生成途径。GAN 同时训练两个相互竞争的神经网络，其一是生成器（generator）$G_\theta: \mathbb{R}^d \to \mathbb{R}^D$，它接收先验噪声 $z \sim p(z)$ 并直接输出合成样本 $\hat{x} = G_\theta(z)$，由此隐式诱导出生成样本分布 $p_g$；其二是判别器（discriminator）$D_\phi: \mathbb{R}^D \to (0, 1)$，它接收真实数据集样本 $x \sim p_{\text{data}}$ 或生成器伪造样本 $\hat{x} \sim p_g$，输出该输入来自真实数据集的概率估计。两个网络构成如下双人零和极小极大博弈（minimax game）目标

$$\min_\theta \max_\phi V(D_\phi, G_\theta) = \mathbb{E}_{x \sim p_{\text{data}}}\!\left[\ln D_\phi(x)\right] + \mathbb{E}_{z \sim p(z)}\!\left[\ln\left(1 - D_\phi(G_\theta(z))\right)\right]$$

在该博弈中，判别器 $D_\phi$ 试图最大化真伪二分类交叉熵准确率（对真样本输出趋近 $1$，对伪造样本输出趋近 $0$），而生成器 $G_\theta$ 则借助判别器回传的输入空间梯度 $\nabla_{\hat{x}} D_\phi(\hat{x})$ 调整自身参数，力图令合成样本逼真到使判别器无法分辨。双网络前向博弈回路与流形分离时的判别梯度对比如下图所示。

[^gan-origin]: 生成对抗网络由 Ian Goodfellow 等人于 2014 年在《Generative Adversarial Nets》（NeurIPS）中提出；针对判别器饱和与训练不稳定问题，Martin Arjovsky、Soumith Chintala 与 Léon Bottou 于 2017 年提出瓦瑟斯坦生成对抗网络（《Wasserstein GAN》，ICML），Ishaan Gulrajani 等人随后提出梯度惩罚改进 WGAN-GP（《Improved Training of Wasserstein GANs》，NeurIPS 2017）。

![生成对抗网络双网络极小极大博弈回路与真伪流形无交集时的判别梯度对比。左侧展示生成器利用判别器回传梯度更新参数的闭环；右侧表明当真伪低维流形分离时，最优二分类判别器在两端进入平坦饱和区导致生成器梯度趋零，而满足 1-利普希茨约束的瓦瑟斯坦评论家处处保持恒定斜率梯度。](fig/gan_mechanics.svg){width=94%}

在理想非参数假设（即网络表达力足够充分）下，可以先固定生成器分布 $p_g$ 求取最优判别器 $D^\star(x)$。将目标泛函改写为样本空间积分 $V(D, G) = \int \left[p_{\text{data}}(x) \ln D(x) + p_g(x) \ln(1 - D(x))\right] \mathrm{d}x$，对被积函数关于标量 $D(x) \in (0, 1)$ 求一阶导数并令其为零，立即解得贝叶斯最优判别器

$$D^\star(x) = \frac{p_{\text{data}}(x)}{p_{\text{data}}(x) + p_g(x)}$$

将 $D^\star(x)$ 代回原价值函数并记混合平均分布 $m(x) = \frac{1}{2}(p_{\text{data}}(x) + p_g(x))$，生成器的外层极小化目标精确化简为

$$V(D^\star, G_\theta) = D_{\text{KL}}(p_{\text{data}} \parallel m) + D_{\text{KL}}(p_g \parallel m) - \ln 4 = 2 D_{\text{JS}}(p_{\text{data}} \parallel p_g) - \ln 4$$

其中 $D_{\text{JS}}(p_{\text{data}} \parallel p_g)$ 为对称且恒取有界值 $[0, \ln 2]$ 的 Jensen-Shannon 散度（简称 JS 散度）。由于 JS 散度当且仅当两个分布处处相等时取最小值 $0$，上述博弈的全局纳什均衡点唯一对应 $p_g = p_{\text{data}}$ 且此时判别器处处输出 $D^\star(x) \equiv \frac{1}{2}$，全局最小价值为 $-\ln 4$。

然而在有限维参数空间用交替梯度法求解鞍点时，经典 GAN 极易出现两类失稳病理。第一类是判别器饱和引发生成器梯度消失。真实数据与生成器合成样本均集中在高维环境空间 $\mathbb{R}^D$ 内的低维流形上，训练中前期两个流形的支撑集（support）几乎处处无交集；大容量判别器极易用超平面将真伪样本完美分开，使伪造样本处 $D_\phi(G_\theta(z))$ 趋近 $0$、JS 散度恒停留在饱和常数 $\ln 2$，生成器损失 $\ln(1 - D_\phi(G_\theta(z)))$ 落入平坦零斜率区而梯度下溢（工程上改最小化 $-\ln D_\phi(G_\theta(z))$ 虽能缓解起点零梯度，却易增大梯度方差）。第二类是模式坍塌（mode collapse）与旋转震荡。面对包含众多模式簇的数据分布，生成器一旦发现某个局部簇能骗过当前判别器，便会将全部潜向量 $z$ 扎堆映射到该单一模式上；判别器随后重兵围堵该模式，生成器又整体跳往另一局部簇，导致生成样本严重缺乏多样性。

判别器饱和的根源在于 JS 散度在支撑集无重叠时发生突变，无法连续反映互不相交分布之间的空间距离。瓦瑟斯坦生成对抗网络（Wasserstein GAN，简称 WGAN）将其替换为最优传输中的瓦瑟斯坦-1 距离（Wasserstein-1 distance，又称推土机距离 Earth-Mover distance）$\inf_{\gamma \in \Pi(p_{\text{data}}, p_g)} \mathbb{E}_{(x, y) \sim \gamma}[\|x - y\|_2]$；即便两个点分布不相交且相距 $\Delta$，其推土机距离仍等于平滑线性函数 $\Delta$。WGAN 利用 Kantorovich-Rubinstein 对偶定理将其转化为实值评论家网络（critic）$f_\phi: \mathbb{R}^D \to \mathbb{R}$ 的优化问题，并在真伪样本随机插值点 $\hat{x} = \tau x + (1 - \tau) G_\theta(z)$（$\tau \sim \mathcal{U}(0, 1)$）上施加梯度惩罚（gradient penalty，即 WGAN-GP）以强制评论家满足 1-利普希茨连续性（1-Lipschitz continuity，输入梯度范数处处接近 $1$），评论家损失函数为

$$\min_\phi \mathcal{L}_{\text{WGAN-GP}}(\phi) = \mathbb{E}_{z \sim p(z)}\!\left[f_\phi(G_\theta(z))\right] - \mathbb{E}_{x \sim p_{\text{data}}}\!\left[f_\phi(x)\right] + \lambda \, \mathbb{E}_{\hat{x}}\!\left[\left(\|\nabla_{\hat{x}} f_\phi(\hat{x})\|_2 - 1\right)^2\right]$$

配套代码中的 `critic_gradient_comparison` 函数以间距为 $\Delta$ 的一维真伪窄高斯分布为例，定量对比了最优二分类判别器在伪造样本中心诱导的生成器梯度模长与 1-利普希茨瓦瑟斯坦评论家的恒定单位梯度（当间距从 $0.3$ 拉大到 $3.0$ 时，JS 博弈梯度从 $1.57$ 骤降至 $10^{-30}$ 量级，而 WGAN 评论家梯度始终稳定保持为 $1.0$），代码如下所示。

```python
def critic_gradient_comparison(separation, sigma=0.25):
    """对比真伪高斯分布间距为 separation 时饱和判别器梯度与 1-Lipschitz 评论家梯度。"""
    x_fake = separation
    logit = (separation * separation - 2.0 * separation * x_fake) / (2.0 * sigma * sigma)
    d_star = 1.0 / (1.0 + math.exp(-logit)) if logit >= -500.0 else 0.0
    # 极小极大生成器目标 ln(1 - D*(x)) 在伪造分布中心 x = separation 处的梯度模长
    js_grad_norm = abs(d_star * separation / (sigma * sigma))
    wgan_grad_norm = 1.0
    return {"d_star": d_star, "js_grad_norm": js_grad_norm, "wgan_grad_norm": wgan_grad_norm}
```

在视觉架构与跨域应用上，深度卷积生成对抗网络（Deep Convolutional GAN，简称 DCGAN）剔除全连接隐藏层与池化层，在生成器中用转置卷积（见 6.1.4）配批归一化与 ReLU 上采样，在判别器中用步长卷积配 LeakyReLU 下采样。针对无成对样本的跨域图像转换，循环一致性生成对抗网络（CycleGAN）同时训练双向映射 $G: X \to Y$ 与 $F: Y \to X$，叠加循环重构约束 $\mathbb{E}_{x}[\|F(G(x)) - x\|_1] + \mathbb{E}_{y}[\|G(F(y)) - y\|_1]$ 以保留原图空间结构与语义主体。

## 去噪扩散概率模型的前向加噪与反向去噪推导

无论 VAE 还是 GAN，都试图训练单个解码器或生成器在一次前向传递中直接完成从简单高斯噪声到复杂高维数据流形的剧烈拓扑形变。受非平衡热力学启发并由 Jonathan Ho 等人系统化的去噪扩散概率模型（denoising diffusion probabilistic model，简称 DDPM）[^ddpm-origin]采取了截然不同的分治策略，先通过一个不含任何可学习参数的固定前向扩散过程，分 $T$ 个微小时间步（典型设定 $T = 1000$）向真实样本逐步搀入微量高斯噪声，直至复杂的数据分布被彻底抹平为各向同性标准正态分布；随后训练一个参数共享的时间条件神经网络去拟合每一步微小的反向去噪转移分布，在生成推理时从纯高斯噪声出发逆向迭代还原出清晰样本。扩散模型前向闭式加噪、反向迭代去噪与后续流匹配直线轨迹的关系如下图所示。

[^ddpm-origin]: 热力学扩散生成思想最早由 Jascha Sohl-Dickstein 等人于 2015 年（《Deep Unsupervised Learning using Nonequilibrium Thermodynamics》，ICML）提出；Jonathan Ho、Ajay Jain 与 Pieter Abbeel 于 2020 年在《Denoising Diffusion Probabilistic Models》（NeurIPS）中提出噪声预测重参数化与简化均方误差目标，使其图像生成质量首次全面超越生成对抗网络；Yang Song 等人随后在《Score-Based Generative Modeling through Stochastic Differential Equations》（ICLR 2021）中将离散扩散与连续时间分数匹配随机微分方程统一到同一数学框架之下。

![去噪扩散概率模型前向闭式加噪、反向迭代去噪与流匹配直线传输轨迹及潜空间引导对比。上半部分展示任意步闭式前向加噪与共享参数反向逐步去噪链路；下半部分对比传统扩散的高曲率路径与直线流匹配的恒定速度场路径，并总结潜空间压缩与无分类器引导两项核心工程技术。](fig/diffusion_flow.svg){width=94%}

设原始干净数据样本为 $x_0 \sim q(x_0)$，前向扩散过程（forward process）是一条预设单步方差进度表（variance schedule）$0 < \beta_1 < \beta_2 < \dots < \beta_T < 1$ 的马尔可夫链 $q(x_{1:T} \mid x_0) = \prod_{t=1}^T q(x_t \mid x_{t-1})$，每一步在轻微衰减上一时刻信号幅度的同时叠加独立高斯噪声

$$q(x_t \mid x_{t-1}) = \mathcal{N}\!\left(x_t; \sqrt{1 - \beta_t} \, x_{t-1}, \, \beta_t I\right)$$

如果在每次随机梯度下降训练迭代中都要把样本真正一步步循环加噪几百次才能拿到 $x_t$，训练开销将难以承受。幸运的是，依托独立高斯随机变量线性组合仍服从高斯分布（均值相加、方差相加）的优良性质，前向过程在任意时刻 $t$ 的边缘条件分布拥有一步直达的解析闭式公式。记单步信号保留比例 $\alpha_t = 1 - \beta_t$ 以及从第 $1$ 步到第 $t$ 步的累积信号保留乘积 $\bar{\alpha}_t = \prod_{s=1}^t \alpha_s$，将单步递推式 $x_t = \sqrt{\alpha_t} x_{t-1} + \sqrt{1 - \alpha_t} \epsilon_t$（$\epsilon_t \sim \mathcal{N}(0, I)$）向前回代一步可得

$$x_t = \sqrt{\alpha_t \alpha_{t-1}} \, x_{t-2} + \sqrt{\alpha_t (1 - \alpha_{t-1})} \, \epsilon_{t-1} + \sqrt{1 - \alpha_t} \, \epsilon_t$$

上式右侧后两项相互独立且均值为零，它们的方差之和恰好化简为 $\alpha_t(1 - \alpha_{t-1}) + (1 - \alpha_t) = 1 - \alpha_t \alpha_{t-1}$。依数学归纳法一路回代至 $x_0$，任意第 $t$ 步加噪状态的条件分布严格等于

$$q(x_t \mid x_0) = \mathcal{N}\!\left(x_t; \sqrt{\bar{\alpha}_t} \, x_0, \, (1 - \bar{\alpha}_t) I\right), \quad \text{即 } x_t = \sqrt{\bar{\alpha}_t} \, x_0 + \sqrt{1 - \bar{\alpha}_t} \, \epsilon, \quad \epsilon \sim \mathcal{N}(0, I)$$

当步数 $T$ 足够大且进度表设计合理使得 $\bar{\alpha}_T \to 0$ 时，终端分布 $q(x_T \mid x_0)$ 自然收敛于不含任何原始样本信息的标准高斯先验 $\mathcal{N}(0, I)$，且任意中间时刻的总能量二阶矩（当 $\mathbb{E}[x_0] = 0, \operatorname{Cov}(x_0) = I$ 时）恒保持单位方差 $(\sqrt{\bar{\alpha}_t})^2 + (1 - \bar{\alpha}_t) = 1$（因此也称方差保持扩散过程）。配套代码中的 `make_alpha_bars` 与 `diffusion_forward_closed_form` 演示了这一任意步一步闭式加噪过程（`code/test.py` 同时将其与逐步循环加噪做了蒙特卡洛均值与方差核对），代码如下所示。

```python
def make_alpha_bars(betas):
    """由前向加噪方差序列 beta_1..beta_T 预计算累积信号保留系数 alpha_bar_t。"""
    alpha_bars = []
    prod = 1.0
    for b in betas:
        prod *= 1.0 - b
        alpha_bars.append(prod)
    return alpha_bars


def diffusion_forward_closed_form(x0, eps, alpha_bar_t):
    """利用高斯可加性一步闭式采样第 t 步加噪状态 x_t。"""
    signal_scale = math.sqrt(alpha_bar_t)
    noise_scale = math.sqrt(1.0 - alpha_bar_t)
    return [signal_scale * v + noise_scale * e for v, e in zip(x0, eps)]
```

生成采样需逆转扩散链，从 $p(x_T) = \mathcal{N}(0, I)$ 出发逐步采样反向转移 $p_\theta(x_{t-1} \mid x_t) = \mathcal{N}(x_{t-1}; \mu_\theta(x_t, t), \sigma_t^2 I)$（当 $\beta_t$ 足够小时真实反向转移近似服从高斯分布）。虽然未知 $x_0$ 时的边缘反向分布 $q(x_{t-1} \mid x_t)$ 难以直接求取，但以干净样本 $x_0$ 为额外条件时，贝叶斯后验 $q(x_{t-1} \mid x_t, x_0) = q(x_t \mid x_{t-1}) q(x_{t-1} \mid x_0) / q(x_t \mid x_0)$ 完全由高斯密度相乘除构成，配方法直接给出精确解析解

$$q(x_{t-1} \mid x_t, x_0) = \mathcal{N}\!\left(x_{t-1}; \tilde{\mu}_t(x_t, x_0), \, \tilde{\beta}_t I\right)$$

其中方差 $\tilde{\beta}_t = \frac{1 - \bar{\alpha}_{t-1}}{1 - \bar{\alpha}_t} \beta_t$ 为固定常数，均值 $\tilde{\mu}_t(x_t, x_0) = \frac{\sqrt{\bar{\alpha}_{t-1}} \beta_t}{1 - \bar{\alpha}_t} x_0 + \frac{\sqrt{\alpha_t}(1 - \bar{\alpha}_{t-1})}{1 - \bar{\alpha}_t} x_t$。写出轨迹负对数似然变分上界后，第 $t$ 步子目标归结为最小化 $D_{\text{KL}}(q(x_{t-1} \mid x_t, x_0) \parallel p_\theta(x_{t-1} \mid x_t))$，即令 $\mu_\theta(x_t, t)$ 逼近 $\tilde{\mu}_t(x_t, x_0)$。

将前向闭式方程反解出的 $x_0 = \frac{1}{\sqrt{\bar{\alpha}_t}}\left(x_t - \sqrt{1 - \bar{\alpha}_t} \, \epsilon\right)$ 代入后验均值，可得 $\tilde{\mu}_t = \frac{1}{\sqrt{\alpha_t}} \left(x_t - \frac{\beta_t}{\sqrt{1 - \bar{\alpha}_t}} \epsilon\right)$。由于 $x_t$ 已知，Ho 等人按同构形式令 $\mu_\theta(x_t, t) = \frac{1}{\sqrt{\alpha_t}} \left(x_t - \frac{\beta_t}{\sqrt{1 - \bar{\alpha}_t}} \epsilon_\theta(x_t, t)\right)$，改由带时间步嵌入的 U-Net 或扩散 Transformer 网络 $\epsilon_\theta(x_t, t)$ 直接预测混入 $x_t$ 的标准高斯噪声 $\epsilon$，并省去前置权重系数以均衡各噪声尺度下的结构学习，得到简洁稳定的简化均方误差训练目标

$$\mathcal{L}_{\text{simple}}(\theta) = \mathbb{E}_{t \sim \mathcal{U}\{1, \dots, T\}, \, x_0 \sim p_{\text{data}}, \, \epsilon \sim \mathcal{N}(0, I)}\!\left[\left\|\epsilon - \epsilon_\theta\!\left(\sqrt{\bar{\alpha}_t} \, x_0 + \sqrt{1 - \bar{\alpha}_t} \, \epsilon, \, t\right)\right\|_2^2\right]$$

这一公式也揭示了去噪扩散与基于分数匹配（score matching）的生成建模之间的严格等价关系。对高斯条件密度 $\ln q(x_t \mid x_0) = -\frac{\|x_t - \sqrt{\bar{\alpha}_t} x_0\|_2^2}{2(1 - \bar{\alpha}_t)} + C$ 关于加噪样本 $x_t$ 求梯度，可得 $\nabla_{x_t} \ln q(x_t \mid x_0) = -\frac{\epsilon}{\sqrt{1 - \bar{\alpha}_t}}$；根据去噪分数匹配定理（Tweedie 公式），最优噪声预测网络在缩放一个负比例系数 $-\frac{1}{\sqrt{1 - \bar{\alpha}_t}}$ 后，学习的正是边缘加噪数据对数概率密度在全空间中的梯度向量场 $\nabla_{x_t} \ln q(x_t)$（即统计物理中的分数函数 score function，它处处指向数据概率密度升高的流形中心方向），从而彻底消除了对配分函数常数项 $Z_\theta$ 的依赖（因为 $\nabla_x \ln Z_\theta = 0$）。训练收敛后，DDPM 从 $x_T \sim \mathcal{N}(0, I)$ 出发，按 $t = T, T-1, \dots, 1$ 依次执行随机朗之万风格反向去噪采样（当 $t = 1$ 时令随机项 $z = 0$）

$$x_{t-1} = \frac{1}{\sqrt{\alpha_t}}\!\left(x_t - \frac{1 - \alpha_t}{\sqrt{1 - \bar{\alpha}_t}} \, \epsilon_\theta(x_t, t)\right) + \sigma_t z, \quad z \sim \mathcal{N}(0, I)$$

## 加速采样、流匹配演进与生成模型前沿综述

标准 DDPM 虽消除了 GAN 的模式坍塌，但采样须串行评估上千次去噪网络，推理延迟比一步生成的 GAN 慢两至三个数量级。由于简化训练目标 $\mathcal{L}_{\text{simple}}$ 仅依赖边缘条件分布 $q(x_t \mid x_0)$ 而未限定相邻步转移必为马尔可夫链，去噪扩散隐式模型（denoising diffusion implicit model，简称 DDIM）构造出共享同一边缘分布的非马尔可夫过程，将反向随机噪声方差置零，得到无需重训原网络的确定性跳步公式。在稀疏时间子序列（如 $20$ 至 $50$ 步）上，每步先由 $x_t$ 与预测噪声 $\hat{\epsilon}$ 反推干净估计 $\hat{x}_0 = (x_t - \sqrt{1 - \bar{\alpha}_t} \hat{\epsilon}) / \sqrt{\bar{\alpha}_t}$，再直接跳向下一目标时刻 $t_{\text{prev}}$

$$x_{t_{\text{prev}}} = \sqrt{\bar{\alpha}_{t_{\text{prev}}}} \, \hat{x}_0 + \sqrt{1 - \bar{\alpha}_{t_{\text{prev}}}} \, \hat{\epsilon}$$

DDIM 既将采样步数压缩二十倍以上，又确立了初态噪声 $x_T$ 与生成样本 $x_0$ 之间的确定性可逆映射（连续极限下对应概率流常微分方程 probability flow ODE），支持将真实图像反演回潜噪声空间做精细编辑。

从常微分方程视角看，采样即沿时间依赖速度场 $\frac{\mathrm{d}x_t}{\mathrm{d}t} = v_\theta(x_t, t)$ 从 $t = 0$（噪声 $z_0 \sim \mathcal{N}(0, I)$）积分至 $t = 1$（数据 $x_1 \sim p_{\text{data}}$）。传统扩散系数诱导的轨迹空间曲率较大，步数少于 $10$ 步时离散截断误差剧增。流匹配（Flow Matching）与修正流（Rectified Flow）[^flow-origin]直接在先验样本 $z_0$ 与数据样本 $x_1$ 间架设欧氏最短直线插值路径

$$x_t = (1 - t) z_0 + t x_1, \quad t \in [0, 1]$$

对该直线路径关于时间 $t$ 求导，单条样本对的瞬时条件速度恒定等于不随时间改变的位移向量 $\frac{\mathrm{d}x_t}{\mathrm{d}t} = x_1 - z_0$。神经网络直接参数化连续速度场 $v_\theta(x_t, t)$，通过极小化如下条件流匹配均方误差目标直接学习边缘期望速度场

$$\mathcal{L}_{\text{FM}}(\theta) = \mathbb{E}_{t \sim \mathcal{U}(0, 1), \, z_0 \sim \mathcal{N}(0, I), \, x_1 \sim p_{\text{data}}}\!\left[\left\|v_\theta\big((1 - t) z_0 + t x_1, \, t\big) - (x_1 - z_0)\right\|_2^2\right]$$

由于学习目标从源头上鼓励传输轨迹尽可能拉直（还可通过重耦合再流蒸馏 reflow 进一步消除不同路径交叉引起的局部弯曲），流匹配模型配合普通一阶欧拉求解器在极少步数内即可高精度复原多峰目标分布，已成为新一代前沿视觉与音频生成基础模型的主流训练范式。配套代码中的 `rectified_flow_euler_sample` 展示了沿速度场执行欧拉积分采样的简洁过程（`code/test.py` 验证了仅用 $25$ 步即可将标准单峰高斯噪声对称搬运至双峰混合高斯分布），代码如下所示。

[^flow-origin]: 连续正则化流的流匹配训练框架由 Yaron Lipman 等人（《Flow Matching for Generative Modeling》，ICLR 2023）与直线传输修正流由 Xingchao Liu、Chengyue Gong 与 Qiang Liu（《Flow Straight and Fast, Learning to Generate and Transfer Data with Rectified Flow》，ICLR 2023）独立提出；Robin Rombach 等人提出的潜空间扩散架构（《High-Resolution Image Synthesis with Latent Diffusion Models》，CVPR 2022）与 Jonathan Ho、Tim Salimans 提出的无分类器引导（《Classifier-Free Diffusion Guidance》，2022）共同构成了现代可控高分辨率生成系统的工程支柱。

```python
def rectified_flow_euler_sample(z0_list, velocity_fn, num_steps):
    """沿常微分方程 dx_t / dt = v(x_t, t) 用欧拉法将先验噪声传输至目标数据分布。"""
    dt = 1.0 / num_steps
    xs = list(z0_list)
    for step in range(num_steps):
        t = step * dt
        xs = [x + dt * velocity_fn(x, t) for x in xs]
    return xs
```

要将扩散与流匹配推向高清可控生成，还须化解像素空间冗余算力与语义条件对齐两项瓶颈。潜空间扩散模型（latent diffusion model，简称 LDM）采用两阶段解耦架构，先用融合感知损失与块对抗损失的自编码器将图像 $x \in \mathbb{R}^{H \times W \times 3}$ 下采样压缩至紧凑潜空间 $z = \mathcal{E}(x) \in \mathbb{R}^{(H/8) \times (W/8) \times C}$，再完全在低维潜空间内训练去噪或流匹配主干，使单步计算量降低数十倍，采样完成后调用一次解码器 $\mathcal{D}(z_0)$ 即可还原高清图像。

在语义条件控制方面，早期分类器引导（classifier guidance）按 $\nabla_{x_t} \ln p(x_t \mid c) = \nabla_{x_t} \ln p(x_t) + \nabla_{x_t} \ln p(c \mid x_t)$ 额外训练带噪图像分类器并叠加其梯度，工程耦合重且易生对抗伪影。无分类器引导（classifier-free guidance，简称 CFG）省去外部分类器，仅在训练条件去噪网络 $\epsilon_\theta(x_t, t, c)$ 时以 $10\%$ 至 $20\%$ 的概率将条件 $c$ 置为空占位符 $\varnothing$，推理时沿隐式条件梯度方向按权重 $w > 1$ 做线性外推

$$\hat{\epsilon}_\theta(x_t, t, c) = \epsilon_\theta(x_t, t, \varnothing) + w \cdot \big(\epsilon_\theta(x_t, t, c) - \epsilon_\theta(x_t, t, \varnothing)\big)$$

适度增大 $w$ 能显著强化语义贴合度与清晰度；若需施加姿态骨骼、边缘线稿或深度图等空间几何控制，ControlNet 则冻结预训练主干并以零初始化卷积（zero convolution）注入旁路编码特征。配套代码 `ddim_cfg_reverse_step` 串联了 CFG 外推与 DDIM 单步反向更新，如下所示。

```python
def ddim_cfg_reverse_step(xt, eps_uncond, eps_cond, ab_t, ab_prev, guidance_w=1.0):
    """结合无分类器引导（CFG）与确定性 DDIM 公式执行单步反向去噪更新。"""
    eps_hat = [
        eu + guidance_w * (ec - eu) for eu, ec in zip(eps_uncond, eps_cond)
    ]
    inv_sqrt_ab = 1.0 / math.sqrt(ab_t)
    noise_t = math.sqrt(1.0 - ab_t)
    x0_pred = [(x - noise_t * e) * inv_sqrt_ab for x, e in zip(xt, eps_hat)]
    sig_prev = math.sqrt(ab_prev)
    noise_prev = math.sqrt(1.0 - ab_prev)
    return [sig_prev * x0 + noise_prev * e for x0, e in zip(x0_pred, eps_hat)]
```

站在现代生成模型的整体高度横向对比三类前沿序列与空间建模路线，可以清晰看清各自的适用边界。第一类是自回归离散词元序列生成，天然契合自然语言与程序代码等变长离散符号数据，支持精确键值缓存（KV cache）增量推理与上下文少样本学习，但在直接建模二维连续视觉信号时依赖有损矢量量化分词器且空间因果扫描顺序缺乏各向同性先验。第二类是掩码离散扩散模型（masked discrete diffusion，即吸收态离散扩散），在离散词表上将连续高斯加噪替换为按比例随机掩盖词元为 `[MASK]`，反向采样时每步并行预测并解锁一批高置信度掩码位置，兼具双向全局上下文感知与任意位置填充编辑优势。第三类是连续潜空间扩散与流匹配模型，直接在连续向量流形上执行双向全局去噪传输，在连续视觉、视频、音频与分子三维坐标生成上拥有显著的保真度与连续插值优势（关于将 Transformer 骨干与多模态自回归、连续潜空间扩散融合在一起的扩散 Transformer 及统一多模态大模型，将在 6.2.6“多模态模型”中深入展开）。

依托潜空间扩散与流匹配底座，生成应用已延伸至多模态创作领域。图像个性化编辑借助确定性 DDIM 反演配交叉注意力替换实现局部属性修改，或用三至五张参考图微调低秩适配权重（如 DreamBooth）重绘特定主体；三维内容生成利用分数蒸馏采样（Score Distillation Sampling，简称 SDS）提炼二维扩散先验优化三维辐射场与高斯泼溅，或由多视角三维潜空间流匹配秒级生成网格资产；神经语音合成则将条件流匹配声学模型与对抗神经声码器（如 HiFi-GAN）结合，凭数秒参考音频即可零样本合成自然语音波形。

## 隐式深度学习层、不动点求导与可微凸优化

回顾前文各类前馈与生成主干网络，传统模块普遍遵循显式计算范式（explicit layers），按固定层数 $L$ 的有向无环计算图逐步执行 $z^{(l)} = f_\theta^{(l)}(z^{(l-1)})$。隐式深度学习层（implicit layers）直接规定输入 $x$ 与输出 $z^\star$ 应当满足的平衡或最优性方程 $g_\theta(z^\star, x) = 0$，将“前向数值求根算法”与“反向解析求导”彻底解耦，其显存与求导机制对照如下图所示。

![显式展开多层计算图与隐式深度均衡层及可微凸优化层的显存与求导机制对照。传统显式展开必须在显存中暂存全部 $L$ 层中间激活以供链式法则逐层回传；隐式均衡层在前向采用黑盒求根器寻找不动点而不记录迭代轨迹，反向依托隐函数定理仅在最终平衡点处求解一次线性方程组，将激活显存降至常数级 $O(1)$。](fig/deq_implicit.svg){width=94%}

隐式层谱系中最具代表性的两类连续与无穷深度模型分别是神经常微分方程（neural ordinary differential equation，简称 Neural ODE）与深度均衡模型（deep equilibrium model，简称 DEQ）[^implicit-origin]。观察 6.1.4 介绍的残差网络递推式 $z^{(l+1)} = z^{(l)} + h_\theta(z^{(l)}, l)$，当步长趋于无穷小、层数趋于连续区间 $[t_0, t_1]$ 时，离散残差块便自然过渡为由神经网络参数化导数场的常微分方程初值问题 $\frac{\mathrm{d}z(t)}{\mathrm{d}t} = h_\theta(z(t), t)$，层输出定义为积分终值 $z(t_1) = z(t_0) + \int_{t_0}^{t_1} h_\theta(z(t), t) \, \mathrm{d}t$。前向传播可交由任意成熟的自适应步长 Runge-Kutta 数值求解器根据局部误差动态调节计算量；反向传播则无须顺着求解器内部几十次试探步回传，直接通过构造并逆向积分连续伴随灵敏度常微分方程（adjoint sensitivity method）即可在常数显存下求取参数梯度。

[^implicit-origin]: 神经常微分方程与伴随灵敏度反向求导由 Ricky T. Q. Chen、Yulia Rubanova、Jesse Bettencourt 与 David Duvenaud 于 2018 年提出（《Neural Ordinary Differential Equations》，NeurIPS 最佳论文）；深度均衡模型由 Shaojie Bai、J. Zico Kolter 与 Vladlen Koltun 于 2019 年提出（《Deep Equilibrium Models》，NeurIPS）；将二次规划作为可微层嵌入深度网络的 OptNet 由 Brandon Amos 与 J. Zico Kolter 于 2017 年提出（《OptNet, Differentiable Optimization as a Layer in Neural Networks》，ICML）。

若在权重共享变换 $z^{(k+1)} = f_\theta(z^{(k)}, x)$（输入特征 $x$ 每步持续注入）中令层数 $k \to \infty$，当映射 $f_\theta(\cdot, x)$ 局部收缩时，隐藏状态将收敛至平衡不动点 $z^\star$。深度均衡模型（DEQ）直接把无穷深权重共享网络的极限输出定义为非线性根方程的隐式解

$$z^\star = f_\theta(z^\star, x), \quad \text{等价于 } g_\theta(z^\star, x) = f_\theta(z^\star, x) - z^\star = 0$$

由于输出仅取决于平衡点 $z^\star$ 本身，DEQ 在前向传播时脱离自动微分计算图，直接调用布罗伊登拟牛顿法（Broyden's method）或安德森加速（Anderson acceleration）求根逼近 $\|f_\theta(z^\star, x) - z^\star\| < \varepsilon$，几十步中间迭代变量随用随弃，显存中仅保留唯一一份平衡态张量 $z^\star$。

前向求根未记录任何计算图，反向传播依靠多元微积分隐函数定理（Implicit Function Theorem，简称 IFT）直接求取标量损失 $\mathcal{L}(z^\star)$ 对参数 $\theta$ 与输入 $x$ 的梯度。设平衡点处雅可比矩阵 $I - \frac{\partial f_\theta(z^\star, x)}{\partial z^\star}$ 可逆，对恒等式 $z^\star(\theta, x) = f_\theta(z^\star(\theta, x), x)$ 两端关于变量 $(\cdot)$（取 $\theta$ 或 $x$）求全导数并展开链式法则，可得

$$\frac{\mathrm{d} z^\star}{\mathrm{d} (\cdot)} = \frac{\partial f_\theta(z^\star, x)}{\partial z^\star} \frac{\mathrm{d} z^\star}{\mathrm{d} (\cdot)} + \frac{\partial f_\theta(z^\star, x)}{\partial (\cdot)}$$

将含 $\frac{\mathrm{d} z^\star}{\mathrm{d} (\cdot)}$ 的项移至等号左侧并左乘逆矩阵（记不动点处状态雅可比矩阵 $J_{f, z^\star} = \frac{\partial f_\theta(z^\star, x)}{\partial z^\star}$），立即解得隐式输出对参数或输入的精确解析导数

$$\frac{\mathrm{d} z^\star}{\mathrm{d} (\cdot)} = \left(I - J_{f, z^\star}\right)^{-1} \frac{\partial f_\theta(z^\star, x)}{\partial (\cdot)}$$

在实际反向传播中，给定上游传来的损失行向量导数 $\frac{\partial \mathcal{L}}{\partial z^\star}$（记对应列向量梯度为 $\nabla_{z^\star} \mathcal{L} = \left(\frac{\partial \mathcal{L}}{\partial z^\star}\right)^\top$），我们绝不会显式构造并求逆庞大的高维矩阵 $I - J_{f, z^\star}$。将 $\frac{\partial \mathcal{L}}{\partial (\cdot)} = \frac{\partial \mathcal{L}}{\partial z^\star} \left(I - J_{f, z^\star}\right)^{-1} \frac{\partial f_\theta(z^\star, x)}{\partial (\cdot)}$ 前半部分提取出来，定义一个与状态 $z^\star$ 同维度的伴随列向量 $u^\star$，令其满足如下单次线性方程组

$$\left(I - J_{f, z^\star}^\top\right) u^\star = \nabla_{z^\star} \mathcal{L}$$

在自动微分框架中，矩阵向量乘积 $J_{f, z^\star}^\top u$ 正好就是仅在最终平衡点 $z^\star$ 处对单层函数 $f_\theta(z^\star, x)$ 执行一次常规向量与雅可比矩阵乘积（vector-Jacobian product，简称 VJP），因此借助共轭梯度或广义极小残量等克雷洛夫子空间迭代线性求解器，只需少量几次单层 VJP 即可解出 $u^\star$，随后再乘上单步偏导即可直接拿到精确参数梯度 $\nabla_\theta \mathcal{L} = \left(\frac{\partial f_\theta(z^\star, x)}{\partial \theta}\right)^\top u^\star$ 与输入梯度 $\nabla_x \mathcal{L} = \left(\frac{\partial f_\theta(z^\star, x)}{\partial x}\right)^\top u^\star$。整个训练过程无需缓存前向求根的任何中间层激活，将激活显存复杂度从显式展开的 $O(L)$ 彻底降为与求解迭代步数无关的常数 $O(1)$。配套代码中的 `deq_fixed_point_and_ift_grad` 以非线性均衡层 $z^\star = \tanh(W z^\star + x)$ 为例完整实现了这一常数显存前向求根与隐函数定理反向求导（`code/test.py` 将其与显式展开 $80$ 层缓存全部激活的逐层反向传播 `unrolled_bptt_grad` 对比，两者梯度误差低至 $10^{-14}$ 双精度浮点舍入极限），核心实现如下所示。

```python
def deq_fixed_point_and_ift_grad(W, x, target, max_iter=80, tol=1e-12):
    """前向不存轨迹迭代求不动点 z* = tanh(W z* + x)，反向用隐函数定理一步求精确梯度。"""
    n = len(x)
    z = [0.0] * n
    for _ in range(max_iter):
        z_next = [math.tanh(sum(W[i][j] * z[j] for j in range(n)) + x[i]) for i in range(n)]
        err = max(abs(a - b) for a, b in zip(z_next, z))
        z = z_next
        if err < tol:
            break
    sech2 = [1.0 - zi * zi for zi in z]
    lhs = [[(1.0 if i == k else 0.0) - sech2[k] * W[k][i] for k in range(n)] for i in range(n)]
    u_star = solve_linear_system(lhs, [zi - ti for zi, ti in zip(z, target)])
    v = [u_star[i] * sech2[i] for i in range(n)]
    grad_W = [[v[i] * z[j] for j in range(n)] for i in range(n)]
    return z, grad_W, v
```

同一套隐函数求导法则还将深度学习的适用边界拓展至带硬约束的可微优化层（differentiable optimization layers）。在机器人控制、电网调度与带守恒律科学计算中，系统要求网络输出严格满足线性等式与不等式硬约束。以 OptNet 为代表的可微凸优化层将层输出直接定义为参数由前序网络预测的严格凸二次规划（quadratic program，简称 QP）最优解

$$z^\star = \arg\min_{z} \; \frac{1}{2} z^\top Q_\theta(x) z + q_\theta(x)^\top z \quad \text{s.t.} \quad A_\theta(x) z = b_\theta(x), \;\; G_\theta(x) z \le h_\theta(x)$$

前向传播调用内点法求解器算出全局唯一最优原变量 $z^\star$ 与对偶乘子 $(\nu^\star, \lambda^\star)$；在最优解处，原对偶变量严格满足 Karush-Kuhn-Tucker 最优性条件（简称 KKT 条件），即驻点方程 $Q z^\star + q + A^\top \nu^\star + G^\top \lambda^\star = 0$、等式约束 $A z^\star - b = 0$ 与互补松弛条件 $\operatorname{diag}(\lambda^\star)(G z^\star - h) = 0$。对这组 KKT 隐式方程直接施加隐函数定理求全微分，反向传播便转化为求解一次共享前向矩阵分解因子的线性 KKT 方程组，使任务损失梯度无缝穿过求解器去端到端训练约束与目标参数 $(Q_\theta, q_\theta, A_\theta, b_\theta, G_\theta, h_\theta)$。

至此，6.1“深度学习基础”的六个小节全部收束。从 6.1.1 至 6.1.3 的统计学习、反向传播与现代优化器，到 6.1.4 与 6.1.5 面向网格、序列与图结构的归纳偏置算子，再到本小节的高维概率生成谱系与隐式均衡优化层，深度学习的核心数学工具已悉数齐备。从下一节 6.2“大模型算法”起，我们将进入以 Transformer 为统一底座的大规模基础模型体系，探讨架构扩展、缩放定律、高效注意力、微调对齐、强化学习推理以及统一多模态生成模型。

## 本节核心问题参考解答

对应开篇学习目标中的四组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于高维生成建模的配分函数挑战以及变分自编码器的下界与求导机制，判别模型 $p_\theta(y \mid x)$ 仅需在有限类别上做 Softmax 归一化求和，而生成模型直接参数化高维连续密度 $p_\theta(x)$ 时需要对近十万维样本空间积分计算配分函数 $Z_\theta = \int \exp(-E_\theta(x))\,\mathrm{d}x$，数值上指数级难解。变分自编码器引入摊销识别网络 $q_\phi(z \mid x)$ 逼近真实潜变量后验，利用 KL 散度非负性导出可微证据下界 $\mathcal{L}_{\text{ELBO}} = \mathbb{E}_{q_\phi(z \mid x)}[\ln p_\theta(x \mid z)] - D_{\text{KL}}(q_\phi(z \mid x) \parallel p(z))$，兼顾高重构似然与标准正态先验规整性；通过重参数化变换 $z = \mu_\phi(x) + \sigma_\phi(x) \odot \epsilon$（$\epsilon \sim \mathcal{N}(0, I)$）将随机采样剥离为外生输入，使梯度得以沿确定性路径低方差无偏回传。

关于生成对抗网络的博弈目标、失稳成因与瓦瑟斯坦距离改进，GAN 令生成器 $G_\theta$ 与判别器 $D_\phi$ 围绕二分类交叉熵展开极小极大博弈 $\min_\theta \max_\phi \mathbb{E}_{p_{\text{data}}}[\ln D_\phi(x)] + \mathbb{E}_{p(z)}[\ln(1 - D_\phi(G_\theta(z)))]$，固定 $G_\theta$ 代入最优判别器 $D^\star = p_{\text{data}} / (p_{\text{data}} + p_g)$ 等价于最小化对称的 Jensen-Shannon 散度。由于高维空间中真伪低维流形支撑集几乎无重叠，判别器极易完美分开真伪样本导致 JS 散度停留在饱和常数 $\ln 2$、生成器梯度消失，交替博弈还易引发所有潜向量扎堆少数样本簇的模式坍塌。WGAN-GP 改用推土机距离的对偶形式并通过梯度范数惩罚 $(\|\nabla_{\hat{x}} f_\phi(\hat{x})\|_2 - 1)^2$ 施加 1-利普希茨约束，使评论家在流形分离区依然处处提供恒定斜率的平滑梯度信号。

关于去噪扩散闭式加噪、噪声预测目标、无分类器引导与流匹配优势，利用独立高斯可加性，前向马尔可夫加噪链在任意第 $t$ 步均可一步闭式写为 $x_t = \sqrt{\bar{\alpha}_t} x_0 + \sqrt{1 - \bar{\alpha}_t} \epsilon$（$\bar{\alpha}_t = \prod_{s=1}^t (1 - \beta_s)$）；结合已知 $x_0$ 时的解析高斯后验并将均值用噪声重参数化，训练化简为预测所加噪声的均方误差 $\mathbb{E}_{t, x_0, \epsilon}[\|\epsilon - \epsilon_\theta(x_t, t)\|_2^2]$，其输出缩放后等价于指向高密度区的分数函数 $\nabla_{x_t} \ln q(x_t)$。无分类器引导由同一网络联合训练有条件与空条件分支，采样时按 $\epsilon_\theta(x_t, \varnothing) + w(\epsilon_\theta(x_t, c) - \epsilon_\theta(x_t, \varnothing))$ 线性外推条件语义方向。相比传统扩散模型在空间中弯曲的高曲率轨迹，流匹配与修正流直接沿直线插值 $x_t = (1 - t) z_0 + t x_1$ 回归恒定速度向量 $x_1 - z_0$，显著降低了数值常微分方程离散截断误差，仅需极少采样步即可高质量还原目标分布。

关于深度均衡层隐函数定理常数显存求导与可微凸优化层原理，深度均衡模型将层输出定义为不动点方程 $z^\star = f_\theta(z^\star, x)$ 的根，前向脱离计算图调用拟牛顿等黑盒求根器找到 $z^\star$ 而不保存迭代历史。反向传播对平衡恒等式两端运用隐函数定理求全导，将梯度计算转化为仅在唯一暂存点 $z^\star$ 处求解单次线性方程组 $(I - J_{f, z^\star}^\top) u^\star = \nabla_{z^\star} \mathcal{L}$ 再左乘单步偏导，彻底摆脱对前向迭代步数的内存依赖，实现 $O(1)$ 激活显存训练。同理，可微凸优化层（如 OptNet）在前向用凸规划求解器求取严格满足硬约束的最优原对偶解，反向对最优解处的 KKT 驻点与互补松弛方程组施加隐函数定理求全微分，实现带硬约束优化求解器的端到端梯度训练。

## 参考来源

- Diederik P. Kingma 与 Max Welling，Auto-Encoding Variational Bayes，《Proceedings of the 2nd International Conference on Learning Representations》（ICLR，2014 年），摊销变分推断、证据下界 ELBO 与随机潜变量重参数化梯度估计器
- Ian Goodfellow 等，Generative Adversarial Nets，《Advances in Neural Information Processing Systems》（NeurIPS，2014 年），以及 Martin Arjovsky 等《Wasserstein GAN》（ICML，2017 年）与 Ishaan Gulrajani 等《Improved Training of Wasserstein GANs》（NeurIPS，2017 年），双网络极小极大博弈、JS 散度饱和机理与 1-利普希茨梯度惩罚
- Jonathan Ho、Ajay Jain 与 Pieter Abbeel，Denoising Diffusion Probabilistic Models，《Advances in Neural Information Processing Systems》（NeurIPS，2020 年），以及 Yang Song 等《Score-Based Generative Modeling through Stochastic Differential Equations》（ICLR，2021 年），闭式高斯加噪、噪声预测简化目标与分数匹配随机微分方程统一框架
- Yaron Lipman 等，Flow Matching for Generative Modeling（ICLR，2023 年），Xingchao Liu 等《Flow Straight and Fast, Learning to Generate and Transfer Data with Rectified Flow》（ICLR，2023 年），以及 Robin Rombach 等《High-Resolution Image Synthesis with Latent Diffusion Models》（CVPR，2022 年），直线向量场流匹配、潜空间压缩扩散与无分类器引导可控生成
- J. Zico Kolter、David Duvenaud 与 Matt Johnson，NeurIPS 2020 Tutorial《Deep Implicit Layers, Neural ODEs, Deep Equilibrium Models, and Beyond》（开源教程讲义），以及 Shaojie Bai 等《Deep Equilibrium Models》（NeurIPS，2019 年）与 Brandon Amos、J. Zico Kolter《OptNet, Differentiable Optimization as a Layer in Neural Networks》（ICML，2017 年），不动点均衡层、隐函数定理常数显存求导与可微凸二次规划层
