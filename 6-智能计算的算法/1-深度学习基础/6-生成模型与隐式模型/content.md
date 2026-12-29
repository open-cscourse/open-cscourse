# 生成模型与隐式模型

在 6.1.1 至 6.1.5 讨论的线性分类器、多层感知机、卷积网络、循环网络与图神经网络中，学习任务大多落脚于判别式建模（discriminative modeling），即在观测输入 $x$ 已知的前提下预测离散类别或连续回归目标的条件概率分布 $p_\theta(y \mid x)$。对一个包含 $K$ 个类别的视觉分类器而言，神经网络只需在高维输入空间中划出区分不同类别的低维决策分界面，输出 $K$ 维打分向量 $s_\theta(x)$ 后执行一次有限项指数求和 $Z(x) = \sum_{k=1}^K \exp(s_{\theta, k}(x))$，即可完成合法的概率归一化。生成式建模（generative modeling）则面临本质上更为严苛的积分约束，它要求模型直接刻画并采样自然观测数据自身的联合概率分布 $p_\theta(x)$ 或条件生成分布 $p_\theta(x \mid c)$。一张分辨率为 $1024 \times 1024$ 的三通道彩色图像处于维数高达 $D = 3145728$ 的连续欧几里得空间 $\mathbb{R}^D$ 中，真实自然图像受三维几何透视、物理光照材质与高级语义规律约束，仅仅栖居在环境空间内体积占比趋近于零的极窄低维流形（manifold）附近。若仿照统计物理引入标量能量函数 $E_\theta(x)$ 将概率密度写成玻尔兹曼分布 $p_\theta(x) = \exp(-E_\theta(x)) / Z_\theta$，为保证全空间概率密度积分为 1，归一化配分函数（partition function）必须定义为遍历整个样本空间的高维积分

$$Z_\theta = \int_{\mathbb{R}^D} \exp(-E_\theta(x)) \, \mathrm{d}x$$

由于模型可学习参数 $\theta$ 嵌在被积指数函数内部，求取最大似然梯度 $\nabla_\theta \ln p_\theta(x) = -\nabla_\theta E_\theta(x) - \nabla_\theta \ln Z_\theta$ 必须在数百万维连续空间内估值该配分函数积分及其参数导数，任何数值网格求和的计算开销都会随维数 $D$ 指数级增长而彻底不可解。与此同时，传统神经网络普遍将前向推理绑定在预先固定层数 $L$ 的显式有向无环计算图上，反向传播必须将全部 $L$ 层中间激活张量常驻于显存之中，难以在常数级激活内存开销下表征连续空间物理场、无穷深均衡不动点以及带硬边界约束的最优规划解。围绕如何绕开高维配分函数积分实现高保真多样化采样，以及如何脱离显式展开计算图对隐式平衡方程执行精确端到端求导，现代深度学习构建起了生成模型与隐式模型的完整算法体系。

## 高维密度谱系与变分自编码器

面对高维配分函数积分难解这一核心矛盾，现代深度生成模型沿着改造归一化结构或直接转换采样路径两条思路，分化出显式密度建模与隐式向量场采样两大分支，其整体谱系如下图所示。

![深度生成建模规避高维配分函数积分的显式密度分支（自回归、正则化流与变分下界）及隐式与向量场采样分支谱系。](fig/gen_taxonomy.svg){width=92%}

显式密度分支保留了对样本对数似然 $\ln p_\theta(x)$ 的精确解析计算或严格可微下界近似，包含三条代表性技术路线。第一条路线是自回归生成模型（autoregressive generative model），它利用概率链式法则将高维联合分布恒等分解为条件概率连乘积 $p_\theta(x) = \prod_{i=1}^D p_\theta(x_i \mid x_1, \dots, x_{i-1})$，使原本跨越百万维的积分分母退化为每一步单维离散词表或量化通道上的有限求和（6.1.5 的循环语言模型与 6.2.1 的自回归 Transformer 均属此类）。自回归模型在训练阶段可借助因果掩码并行求取精确交叉熵似然且多峰模式覆盖完整，但生成采样必须严格按序串行推进 $D$ 步，若直接在像素空间生成一张 $256 \times 256 \times 3$ 图像就需要串行执行 196608 次前向推理。第二条路线是正则化流（normalizing flow），它构造一串严格可逆且雅可比矩阵行列式易于求值的双射变换 $x = f_\theta(z)$ 将简单高斯先验 $p_Z(z)$ 映射为复杂分布，依据多元随机变量换元公式精确写出对数密度 $\ln p_\theta(x) = \ln p_Z(f_\theta^{-1}(x)) - \ln |\det J_{f_\theta}(f_\theta^{-1}(x))|$。正则化流虽彻底省去了数值积分，却迫使网络每一层的隐藏张量维度都必须与原始输入维度 $D$ 严格相等，且算子结构只能选取三角雅可比耦合层等受限可逆模块，限制了高维表征压缩能力。第三条路线是变分自编码器（variational autoencoder，简称 VAE）[^616-vae]，它主动放宽等维可逆约束，引入低维连续潜变量（latent variable）并最大化对数边际似然的变分下界，实现训练稳定的一步前向解码。

隐式与向量场分支则放弃直接求取显式边际似然，转而直接学习将高斯白噪声搬运重塑为真实数据流形的采样映射。其中生成对抗网络（generative adversarial network，简称 GAN）依靠生成器与判别器的双网络极小极大博弈换取一步快速采样与锐利高频细节；去噪扩散与流匹配模型（diffusion and flow matching models）则将剧烈的全局分布拓扑形变拆解为数十至上千步微小局部去噪或常微分方程向量场积分，把高维密度生成转化为无需配分函数的均方误差回归任务，兼顾高样本保真度与完整的多峰模式覆盖。

[^616-vae]: 变分自编码器与重参数化梯度估计器由 Diederik P. Kingma 与 Max Welling 于 2014 年在《Auto-Encoding Variational Bayes》（ICLR）以及 Danilo Jimenez Rezende、Shakir Mohamed 与 Daan Wierstra 同年独立提出，奠定了深度潜变量模型摊销变分推断的数学基础。

变分自编码器假设高维观测样本 $x \in \mathbb{R}^D$ 由低维连续潜变量 $z \in \mathbb{R}^d$（通常 $d \ll D$，例如以 512 维潜向量编码物体姿态、光照方向与材质风格等底层语义因子）控制生成。先验分布取各向同性标准正态分布 $p(z) = \mathcal{N}(z; 0, I)$，解码器神经网络负责参数化条件似然 $p_\theta(x \mid z)$。虽然给定潜编码后的单次条件似然极易求值，但边际似然 $p_\theta(x) = \int p_\theta(x \mid z) p(z) \, \mathrm{d}z$ 依然需要遍积整个潜空间，由贝叶斯公式决定的真实后验分布 $p_\theta(z \mid x) = p_\theta(x \mid z) p(z) / p_\theta(x)$ 同样因分母积分难解而无法直接计算。

为化解后验推断障碍，VAE 引入一个由参数 $\phi$ 控制的编码器网络 $q_\phi(z \mid x)$ 去逼近真实后验 $p_\theta(z \mid x)$。这种利用单个共享权重的神经网络直接从任意输入样本 $x$ 预测其专属变分后验分布均值与方差的策略称为摊销变分推断（amortized variational inference），它将传统变分推断针对每个样本单独迭代优化局部变分参数的昂贵开销摊销到编码器的一次前向传播之中。对单个样本的对数边际似然引入 $q_\phi(z \mid x)$ 并按期望展开，可导出恒等分解

$$\ln p_\theta(x) = \mathbb{E}_{q_\phi(z \mid x)}\!\left[\ln \frac{p_\theta(x, z)}{q_\phi(z \mid x)}\right] + D_{\text{KL}}\!\left(q_\phi(z \mid x) \parallel p_\theta(z \mid x)\right)$$

式中库尔贝克-莱布勒散度（Kullback-Leibler divergence，简称 KL 散度）衡量两个概率分布之间的非对称对数密度比期望，且由琴生不等式保证恒满足非负性 $D_{\text{KL}}(q_\phi(z \mid x) \parallel p_\theta(z \mid x)) \ge 0$。于是，上式右侧第一项构成了样本对数似然的严格可微下界，称为证据下界（evidence lower bound，简称 ELBO）。将联合分布展开为 $p_\theta(x, z) = p_\theta(x \mid z) p(z)$ 后，证据下界化为物理职责清晰的两项之和

$$\mathcal{L}_{\text{ELBO}}(\theta, \phi; x) = \mathbb{E}_{q_\phi(z \mid x)}\!\left[\ln p_\theta(x \mid z)\right] - D_{\text{KL}}\!\left(q_\phi(z \mid x) \parallel p(z)\right) \le \ln p_\theta(x)$$

最大化证据下界 $\mathcal{L}_{\text{ELBO}}$ 同时协调两项竞争目标。第一项期望重构对数似然驱使编码器保留足以令解码器精确还原输入样本 $x$ 的语义特征；第二项先验散度正则约束所有样本编码后的后验分布簇紧密贴合标准正态先验 $\mathcal{N}(0, I)$，防止编码器将后验方差压缩为零而退化为互不连通的孤立死记硬背点，确保训练完成后直接从先验 $z \sim \mathcal{N}(0, I)$ 采样送入解码器也能落在连续平滑的有效语义区域内。当编码器输出对角协方差高斯分布 $q_\phi(z \mid x) = \mathcal{N}(z; \mu_\phi(x), \operatorname{diag}(\sigma_\phi^2(x)))$ 时，它与标准正态先验之间的 KL 散度拥有精确解析闭式解

$$D_{\text{KL}}\!\left(\mathcal{N}(\mu, \operatorname{diag}(\sigma^2)) \parallel \mathcal{N}(0, I)\right) = \frac{1}{2} \sum_{j=1}^d \left(\mu_j^2 + \sigma_j^2 - 1 - \ln \sigma_j^2\right)$$

在端到端反向传播训练时，重构项 $\mathbb{E}_{z \sim q_\phi(z \mid x)}[\ln p_\theta(x \mid z)]$ 内部嵌有一个参数取决于编码器输出 $(\mu_\phi(x), \sigma_\phi(x))$ 的随机采样节点 $z$，标准链式求导无法直接穿过随机抽样过程回传梯度。若借用强化学习中的对数导数得分估计器，仅把解码器重构损失当作黑盒标量奖励而不利用解码器对潜变量的导数信息，蒙特卡洛梯度方差会大到令优化停滞。重参数化技巧（reparameterization trick）将随机抽样剥离为与网络参数完全无关的外生标准高斯噪声 $\epsilon \sim \mathcal{N}(0, I)$，再通过确定性仿射变换合成潜变量

$$z = \mu_\phi(x) + \sigma_\phi(x) \odot \epsilon$$

其中 $\odot$ 表示按元素逐位乘法。经过这一等价变换，期望算子转移到无参固定分布 $p(\epsilon)$ 上，$\epsilon$ 在单次前反向计算中仅充当外生常数，解码器回传的潜空间雅可比梯度 $\nabla_z \ln p_\theta(x \mid z)$ 得以顺着确定性加乘算子低方差无偏穿透至编码器参数 $\phi$，完整机制如下图所示。

![变分自编码器利用重参数化变换将外生高斯噪声与网络参数解耦，使证据下界梯度穿透随机潜变量回传至编码器。](fig/vae_elbo_reparam.svg){width=90%}

函数 `vae_reparam_grad_estimate` 实现了单维高斯潜变量对标准正态先验的解析 KL 散度计算，并用重参数化外生噪声序列估计平方重构期望 $\mathbb{E}_{z \sim \mathcal{N}(\mu, \sigma^2)}[(z - c)^2]$ 关于均值 $\mu$ 与标准差 $\sigma$ 的偏导数（解析真值分别为 $2(\mu - c)$ 与 $2\sigma$，例如当 $\mu = 1.4, \sigma = 0.7, c = -0.6$ 时精确梯度分别为 4.0 与 1.4）。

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

在像素空间直接采用各像素条件独立的高斯似然（等价于像素级均方误差重构损失）时，面对同一潜编码对应的多种合理高频纹理细节，解码器倾向于输出所有可能纹理的条件期望均值以规避大平方惩罚，致使合成图像边缘偏平滑模糊。为消除像素均方折中带来的模糊感，深度生成模型发展出分布对抗博弈与多步迭代去噪两条路线。

## 生成对抗博弈与瓦瑟斯坦梯度惩罚

生成对抗网络（GAN）[^616-gan]摒弃了显式概率密度公式与像素级配对重构损失，通过双网络对抗隐式塑造生成分布。生成器（generator）$G_\theta: \mathbb{R}^d \to \mathbb{R}^D$ 接收低维先验噪声 $z \sim p(z)$ 并一步前向输出合成样本 $\hat{x} = G_\theta(z)$，由此隐式诱导出生成样本分布 $p_g$；判别器（discriminator）$D_\phi: \mathbb{R}^D \to (0, 1)$ 接收真实样本 $x \sim p_{\text{data}}$ 或伪造样本 $\hat{x} \sim p_g$，输出该输入源自真实数据集的概率估计。两个网络构成双人零和极小极大博弈（minimax game）

$$\min_\theta \max_\phi V(D_\phi, G_\theta) = \mathbb{E}_{x \sim p_{\text{data}}}\!\left[\ln D_\phi(x)\right] + \mathbb{E}_{z \sim p(z)}\!\left[\ln\left(1 - D_\phi(G_\theta(z))\right)\right]$$

判别器力图最大化真伪二分类交叉熵准确率，生成器自身不直接读取任何真实样本，完全依靠判别器对合成样本输入求导回传的空间梯度 $\nabla_{\hat{x}} D_\phi(\hat{x})$ 经链式法则更新生成权重 $\theta$，牵引生成流形逐步移向判别器判定为真的高概率区域。

[^616-gan]: 生成对抗网络由 Ian Goodfellow 等人于 2014 年在《Generative Adversarial Nets》（NeurIPS）中提出；针对流形分离判别饱和问题，Martin Arjovsky、Soumith Chintala 与 Léon Bottou 于 2017 年提出瓦瑟斯坦生成对抗网络（《Wasserstein GAN》，ICML），Ishaan Gulrajani 等人随后提出梯度惩罚方案 WGAN-GP（《Improved Training of Wasserstein GANs》，NeurIPS 2017）。

在网络表达力充分的非参数理想极限下，先固定生成分布 $p_g$ 将价值函数写为样本空间积分 $V(D, G) = \int [p_{\text{data}}(x) \ln D(x) + p_g(x) \ln(1 - D(x))] \, \mathrm{d}x$，对被积标量函数关于 $D(x) \in (0, 1)$ 求导并令 $\frac{p_{\text{data}}(x)}{D(x)} - \frac{p_g(x)}{1 - D(x)} = 0$，立即解得贝叶斯最优判别器

$$D^\star(x) = \frac{p_{\text{data}}(x)}{p_{\text{data}}(x) + p_g(x)}$$

将 $D^\star(x)$ 代回原目标并记真伪混合均值分布 $m(x) = \frac{1}{2}(p_{\text{data}}(x) + p_g(x))$，外层生成器的极小化目标精确化简为

$$V(D^\star, G_\theta) = D_{\text{KL}}(p_{\text{data}} \parallel m) + D_{\text{KL}}(p_g \parallel m) - \ln 4 = 2 D_{\text{JS}}(p_{\text{data}} \parallel p_g) - \ln 4$$

其中 $D_{\text{JS}}(p_{\text{data}} \parallel p_g) \in [0, \ln 2]$ 为对称的詹森-香农散度（Jensen-Shannon divergence，简称 JS 散度）。由于 JS 散度当且仅当两个分布几乎处处相等时取唯一最小值 0，理想博弈的全局纳什均衡唯一对应 $p_g = p_{\text{data}}$，此时最优判别器处处输出 $D^\star(x) \equiv 0.5$，全局最小价值为 $-\ln 4$。

然而在有限维参数空间内用交替随机梯度下降搜寻鞍点时，经典 GAN 极易遭遇两类训练失稳病理，其梯度饱和对比如下图所示。第一类病理是低维流形分离引发判别器饱和与生成器梯度消失。真实数据与生成器输出均栖居在百万维环境空间内的低维子流形上，两个低维子流形在高维空间中一般仅在零测度集上相交，训练中前期它们的支撑集（support）几乎处处分离；高容量判别器极易构造分割超平面将真伪样本以接近 $100\%$ 的准确率完美隔开，使伪造样本附近 $D_\phi(G_\theta(z))$ 趋近 0、JS 散度恒停留在饱和上界常数 $\ln 2$，生成器损失 $\ln(1 - D_\phi(G_\theta(z)))$ 落入平坦零斜率区而梯度下溢（工程上改最小化非饱和损失 $-\ln D_\phi(G_\theta(z))$ 虽能提供非零初值斜率，却容易放大梯度方差并削弱多样性）。第二类病理是模式坍塌（mode collapse）与旋转震荡。面对包含众多语义簇的多峰真实分布，生成器一旦偶然发现某个局部样本簇可骗过当前判别器，就会将全部潜向量 $z$ 扎堆映射至该单一模式以谋取短期低损失；判别器随后集中容量封堵该模式，生成器又整体跳往另一孤立局部簇，循环旋转震荡而无法覆盖完整数据分布。

![生成对抗网络双网络极小极大博弈回路，以及真伪低维流形分离时饱和判别器零梯度与瓦瑟斯坦评论家恒定斜率的对比。](fig/gan_mechanics.svg){width=92%}

判别器饱和的根源在于 JS 散度对互不重叠分布的空间距离不敏感，只要两分布支撑集不相交，无论相距 10 还是 0.001，JS 散度均突变为常数 $\ln 2$。瓦瑟斯坦生成对抗网络（Wasserstein GAN，简称 WGAN）将分布散度替换为最优传输理论中的瓦瑟斯坦-1 距离（Wasserstein-1 distance，即将分布 $p_g$ 的概率质量搬运重塑为 $p_{\text{data}}$ 所需的最小平均搬运距离，又称推土机距离 Earth-Mover distance）

$$W_1(p_{\text{data}}, p_g) = \inf_{\gamma \in \Pi(p_{\text{data}}, p_g)} \mathbb{E}_{(x, y) \sim \gamma}\!\left[\|x - y\|_2\right]$$

其中 $\Pi(p_{\text{data}}, p_g)$ 为边际分布分别等于 $p_{\text{data}}$ 与 $p_g$ 的所有联合耦合分布集合。即便两流形互不相交且间距为 $\Delta$，其推土机距离仍等于处处平滑可微的线性函数 $\Delta$。依据坎托罗维奇-鲁宾斯坦对偶定理（Kantorovich-Rubinstein duality），推土机距离等价于去掉末端 Sigmoid 激活的实值评论家网络（critic）$f_\phi: \mathbb{R}^D \to \mathbb{R}$ 在 1-利普希茨连续约束（1-Lipschitz continuity，要求可微评论家的输入梯度范数处处满足 $\|\nabla_x f_\phi(x)\|_2 \le 1$）下的期望势差上确界。早期 WGAN 采用硬权重裁剪强加利普希茨约束，极易导致深层评论家权重集中于裁剪边界而退化为简单阶跃函数；带梯度惩罚的 WGAN-GP 改在真伪样本随机凸组合连线点 $\hat{x} = \tau x + (1 - \tau) G_\theta(z)$（$\tau \sim \mathcal{U}(0, 1)$）上直接惩罚输入梯度二范数偏离 1 的双侧平方误差

$$\min_\phi \mathcal{L}_{\text{WGAN-GP}}(\phi) = \mathbb{E}_{z \sim p(z)}\!\left[f_\phi(G_\theta(z))\right] - \mathbb{E}_{x \sim p_{\text{data}}}\!\left[f_\phi(x)\right] + \lambda \, \mathbb{E}_{\hat{x}}\!\left[\left(\|\nabla_{\hat{x}} f_\phi(\hat{x})\|_2 - 1\right)^2\right]$$

函数 `critic_gradient_comparison` 定量对比了一维空间内间距为 `separation` 的真伪窄高斯分布（标准差 0.25）下的生成器梯度模长。当分布间距从 0.3 扩大到 3.0 时，经典 JS 博弈判别器输出降至 $10^{-31}$ 量级，诱导梯度从 1.57 衰减至 $10^{-30}$ 以下，而满足 1-利普希茨约束的瓦瑟斯坦评论家始终稳定输出模长为 1.0 的牵引梯度。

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

在卷积骨干与无配对跨域迁移上，深度卷积生成对抗网络（deep convolutional GAN，简称 DCGAN）剔除全连接隐藏层与空间池化层，在生成器中用转置卷积（见 6.1.4）配批归一化与 ReLU 逐级上采样，在判别器中用步长卷积配 LeakyReLU 下采样；循环一致性生成对抗网络（cycle-consistent GAN，简称 CycleGAN）面向无成对样本的跨域风格转换同时训练双向映射 $G: X \to Y$ 与 $F: Y \to X$，在对抗目标外叠加循环重构损失 $\mathbb{E}_{x}[\|F(G(x)) - x\|_1] + \mathbb{E}_{y}[\|G(F(y)) - y\|_1]$ 以保留原图空间几何布局与语义主体。

## 去噪扩散马尔可夫链与分数匹配

单一前向网络要在一步之内将高斯白噪声直接折叠雕刻为复杂多峰流形面临很大优化阻力。受非平衡热力学启发的去噪扩散概率模型（denoising diffusion probabilistic model，简称 DDPM）[^616-ddpm]改走“渐进加噪抹平再逐步去噪重建”的分治路线，先由不含可学习参数的固定前向马尔可夫链分 $T$ 个微小时间步（典型设定 $T = 1000$）向干净样本逐步注入微量高斯噪声，在早期小步仅扰动像素级细微纹理、中期模糊物体局部轮廓、后期彻底抹平全局布局直至退化为各向同性标准正态分布；随后训练一个参数共享的时间条件神经网络逆向拟合每一步微小的条件去噪转移，推理时从纯白噪声出发由粗到细逆向还原清晰样本，整体链路如下图所示。

[^616-ddpm]: 热力学扩散生成最早由 Jascha Sohl-Dickstein 等人于 2015 年（ICML）提出；Jonathan Ho、Ajay Jain 与 Pieter Abbeel 于 2020 年在《Denoising Diffusion Probabilistic Models》（NeurIPS）中提出噪声预测简化目标；Yang Song 等人在《Score-Based Generative Modeling through Stochastic Differential Equations》（ICLR 2021）中将离散扩散与连续分数匹配随机微分方程统一到同一框架下。

![去噪扩散概率模型前向任意步一步闭式高斯加噪马尔可夫链与反向预测噪声（等价对数密度分数）逐步还原的逆过程。](fig/ddpm_markov.svg){width=92%}

设干净样本 $x_0 \sim q(x_0)$，给定递增单步方差进度表（variance schedule）$0 < \beta_1 < \beta_2 < \dots < \beta_T < 1$（例如从 $10^{-4}$ 线性增至 $0.02$），前向马尔可夫链 $q(x_{1:T} \mid x_0) = \prod_{t=1}^T q(x_t \mid x_{t-1})$ 的单步高斯加噪转移定义为

$$q(x_t \mid x_{t-1}) = \mathcal{N}\!\left(x_t; \sqrt{1 - \beta_t} \, x_{t-1}, \, \beta_t I\right)$$

依托独立高斯随机变量线性组合仍严格服从高斯分布（均值线性相加、独立方差直接相加）的代数闭合性质，训练时无需串行循环几百步，任意第 $t$ 步加噪状态关于初始样本 $x_0$ 的边缘条件分布拥有一步直达的解析闭式表达。记单步信号功率保留比例 $\alpha_t = 1 - \beta_t$ 以及从第 1 步至第 $t$ 步的累积连乘保留系数 $\bar{\alpha}_t = \prod_{s=1}^t \alpha_s$，将单步递推式 $x_t = \sqrt{\alpha_t} x_{t-1} + \sqrt{1 - \alpha_t} \epsilon_t$（$\epsilon_t \sim \mathcal{N}(0, I)$ 各步独立）向前回代一步可得

$$x_t = \sqrt{\alpha_t \alpha_{t-1}} \, x_{t-2} + \sqrt{\alpha_t (1 - \alpha_{t-1})} \, \epsilon_{t-1} + \sqrt{1 - \alpha_t} \, \epsilon_t$$

右侧后两项是相互独立的零均值高斯噪声，合并协方差系数恰好化简为 $\alpha_t(1 - \alpha_{t-1}) + (1 - \alpha_t) = 1 - \alpha_t \alpha_{t-1}$。依数学归纳法一路回代至 $x_0$，任意第 $t$ 步加噪分布严格等于

$$q(x_t \mid x_0) = \mathcal{N}\!\left(x_t; \sqrt{\bar{\alpha}_t} \, x_0, \, (1 - \bar{\alpha}_t) I\right), \quad x_t = \sqrt{\bar{\alpha}_t} \, x_0 + \sqrt{1 - \bar{\alpha}_t} \, \epsilon, \quad \epsilon \sim \mathcal{N}(0, I)$$

当 $\bar{\alpha}_T \to 0$ 时终端分布自然收敛于标准正态先验 $\mathcal{N}(0, I)$；且若原始数据已标准化为单位方差，任意中间时刻信号与噪声的二阶矩方差权重之和恒保持守恒 $(\sqrt{\bar{\alpha}_t})^2 + (1 - \bar{\alpha}_t) = 1$，因此也称方差保持扩散过程。函数 `make_alpha_bars` 与 `diffusion_forward_closed_form` 实现了累积保留系数预计算与任意步一步闭式加噪。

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

生成采样从先验 $p(x_T) = \mathcal{N}(0, I)$ 出发逆序迭代高斯转移 $p_\theta(x_{t-1} \mid x_t) = \mathcal{N}(x_{t-1}; \mu_\theta(x_t, t), \sigma_t^2 I)$（当前向步长 $\beta_t$ 足够微小时，真实反向转移同样渐近服从高斯分布）。未知 $x_0$ 时的边缘反向分布 $q(x_{t-1} \mid x_t)$ 无法直接求取，但在训练阶段以已知干净样本 $x_0$ 为额外条件时，条件贝叶斯后验 $q(x_{t-1} \mid x_t, x_0) = q(x_t \mid x_{t-1}) q(x_{t-1} \mid x_0) / q(x_t \mid x_0)$ 完全由三个高斯密度相乘除构成，对指数二次型配方即可解出精确解析后验

$$q(x_{t-1} \mid x_t, x_0) = \mathcal{N}\!\left(x_{t-1}; \tilde{\mu}_t(x_t, x_0), \, \tilde{\beta}_t I\right)$$

其中后验方差 $\tilde{\beta}_t = \frac{1 - \bar{\alpha}_{t-1}}{1 - \bar{\alpha}_t} \beta_t$ 为固定常数，后验均值 $\tilde{\mu}_t(x_t, x_0) = \frac{\sqrt{\bar{\alpha}_{t-1}} \beta_t}{1 - \bar{\alpha}_t} x_0 + \frac{\sqrt{\alpha_t}(1 - \bar{\alpha}_{t-1})}{1 - \bar{\alpha}_t} x_t$。写出轨迹负对数似然变分上界后，第 $t$ 步子目标归结为令模型均值 $\mu_\theta(x_t, t)$ 逼近真实后验均值 $\tilde{\mu}_t(x_t, x_0)$。将前向闭式方程反解出的 $x_0 = \frac{1}{\sqrt{\bar{\alpha}_t}}(x_t - \sqrt{1 - \bar{\alpha}_t} \, \epsilon)$ 代入后验均值消去 $x_0$，可得 $\tilde{\mu}_t = \frac{1}{\sqrt{\alpha_t}} \left(x_t - \frac{\beta_t}{\sqrt{1 - \bar{\alpha}_t}} \epsilon\right)$。按同构代数形式令 $\mu_\theta(x_t, t) = \frac{1}{\sqrt{\alpha_t}} \left(x_t - \frac{\beta_t}{\sqrt{1 - \bar{\alpha}_t}} \epsilon_\theta(x_t, t)\right)$，改由融合时间步嵌入的 U-Net 或扩散 Transformer 网络 $\epsilon_\theta(x_t, t)$ 直接预测混入 $x_t$ 的标准高斯噪声 $\epsilon$，并省去偏向极小噪声步的前置权重系数以把网络容量引导至决定语义布局的中高噪声尺度，最终训练目标化简为稳健的均方误差损失

$$\mathcal{L}_{\text{simple}}(\theta) = \mathbb{E}_{t \sim \mathcal{U}\{1, \dots, T\}, \, x_0 \sim p_{\text{data}}, \, \epsilon \sim \mathcal{N}(0, I)}\!\left[\left\|\epsilon - \epsilon_\theta\!\left(\sqrt{\bar{\alpha}_t} \, x_0 + \sqrt{1 - \bar{\alpha}_t} \, \epsilon, \, t\right)\right\|_2^2\right]$$

这一噪声预测目标与统计物理中的分数匹配（score matching）严格等价。分数函数（score function）定义为数据对数概率密度对样本坐标的梯度向量场 $\nabla_x \ln p(x)$；由于配分函数 $Z_\theta$ 是与样本坐标 $x$ 无关的积分常数，对 $x$ 求导时 $\nabla_x \ln Z_\theta = 0$ 自然消去，从根源上避开了配分函数难解性。更进一步，多尺度高斯加噪还将极窄数据流形扩散铺满整个环境空间，填平了不同模式簇之间的低密度荒漠区，使网络在全空间都能学到可靠的梯度方向。对条件高斯密度求导得 $\nabla_{x_t} \ln q(x_t \mid x_0) = -\frac{\epsilon}{\sqrt{1 - \bar{\alpha}_t}}$，由去噪分数匹配定理（Tweedie 公式）可知最优噪声预测器满足 $\epsilon_\theta^\star(x_t, t) = -\sqrt{1 - \bar{\alpha}_t} \, \nabla_{x_t} \ln q(x_t)$，即预测所加噪声的反方向恰为指向高密度数据流形的分数引力场。训练收敛后，DDPM 从 $x_T \sim \mathcal{N}(0, I)$ 出发沿 $t = T, \dots, 1$ 逐步执行随机反向去噪采样（$t = 1$ 时取 $z = 0$）

$$x_{t-1} = \frac{1}{\sqrt{\alpha_t}}\!\left(x_t - \frac{1 - \alpha_t}{\sqrt{1 - \bar{\alpha}_t}} \, \epsilon_\theta(x_t, t)\right) + \sigma_t z, \quad z \sim \mathcal{N}(0, I)$$

## 直线流匹配、潜空间引导与多模态前沿

标准 DDPM 需串行执行上千次去噪网络前向评估，推理延迟比一步生成的 GAN 慢两至三个数量级。注意到训练损失 $\mathcal{L}_{\text{simple}}$ 仅依赖单时刻边缘条件分布 $q(x_t \mid x_0)$ 而与跨步联合分布形式无关，去噪扩散隐式模型（denoising diffusion implicit model，简称 DDIM）构造出共享同一族边缘分布的非马尔可夫过程并将反向随机噪声方差置零，导出无需重训原网络的确定性跳步公式。在抽取的稀疏时间子序列（如 20 至 50 步）上，每一步先由 $x_t$ 与预测噪声 $\hat{\epsilon}$ 反推干净样本估计 $\hat{x}_0 = (x_t - \sqrt{1 - \bar{\alpha}_t} \hat{\epsilon}) / \sqrt{\bar{\alpha}_t}$，再直接跨步跳向下一目标时刻 $t_{\text{prev}}$

$$x_{t_{\text{prev}}} = \sqrt{\bar{\alpha}_{t_{\text{prev}}}} \, \hat{x}_0 + \sqrt{1 - \bar{\alpha}_{t_{\text{prev}}}} \, \hat{\epsilon}$$

DDIM 在把推理步数压缩二十倍以上的同时，还在初态噪声 $x_T$ 与生成样本 $x_0$ 之间建立了对应概率流常微分方程（probability flow ODE）的确定性可逆双射，允许将真实图像沿逆向常微分方程反演回潜噪声空间实施局部编辑。

从连续时间常微分方程 $\frac{\mathrm{d}x_t}{\mathrm{d}t} = v_\theta(x_t, t)$ 视角审视，传统扩散系数 $\sqrt{\bar{\alpha}_t}$ 与 $\sqrt{1 - \bar{\alpha}_t}$ 诱导的概率传输轨迹在欧氏空间中具有较大弯曲曲率，当离散步数压缩至 10 步以内时数值积分截断误差急剧上升。流匹配（flow matching）与修正流（rectified flow）[^616-flow]抛弃复杂的弯曲加噪进度表，直接在先验噪声样本 $z_0 \sim \mathcal{N}(0, I)$（对应 $t=0$）与真实数据样本 $x_1 \sim p_{\text{data}}$（对应 $t=1$）之间建立欧氏空间最短直线插值路径

$$x_t = (1 - t) z_0 + t x_1, \quad t \in [0, 1]$$

对直线插值关于时间 $t$ 求导，单条样本对连线的瞬时条件速度恒为不随时间改变的位移向量 $\frac{\mathrm{d}x_t}{\mathrm{d}t} = x_1 - z_0$。神经网络直接参数化连续速度向量场 $v_\theta(x_t, t)$，通过极小化条件流匹配回归损失拟合边缘期望速度场

$$\mathcal{L}_{\text{FM}}(\theta) = \mathbb{E}_{t \sim \mathcal{U}(0, 1), \, z_0 \sim \mathcal{N}(0, I), \, x_1 \sim p_{\text{data}}}\!\left[\left\|v_\theta\big((1 - t) z_0 + t x_1, \, t\big) - (x_1 - z_0)\right\|_2^2\right]$$

拉直后的传输路径显著降低了低阶欧拉求解器的离散截断误差，若进一步结合重耦合再流蒸馏（reflow）消除不同样本对连线交叉处的速度折向，仅凭十余步乃至数步欧拉积分即可高精度复原多峰目标分布，其轨迹对比与无分类器引导向量外推如下图所示。

[^616-flow]: 流匹配由 Yaron Lipman 等人（《Flow Matching for Generative Modeling》，ICLR 2023）与直线修正流由 Xingchao Liu 等人（《Flow Straight and Fast: Learning to Generate and Transfer Data with Rectified Flow》，ICLR 2023）独立提出；Robin Rombach 等人的潜空间扩散（CVPR 2022）与 Jonathan Ho、Tim Salimans 的无分类器引导（2022）共同构成了现代高分辨率可控生成工程底座。

![连续时间常微分方程直线流匹配压缩离散欧拉采样步数的轨迹对比，以及无分类器引导放大条件语义方向的外推几何。](fig/flow_matching.svg){width=92%}

函数 `rectified_flow_euler_sample` 沿连续速度场执行一阶显式欧拉积分 $\hat{x}_{t + \Delta t} = \hat{x}_t + \Delta t \cdot v_\theta(\hat{x}_t, t)$，仅用 25 个等距时间步即可将标准单峰正态噪声对称地分裂搬运至中心位于 $\pm 2.0$ 的双峰混合高斯目标分布。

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

面向百万像素级高清可控合成，潜空间扩散模型（latent diffusion model，简称 LDM）将感知压缩与语义生成解耦为两阶段。第一阶段用融合感知特征损失与块对抗判别损失的自编码器剔除超高频像素冗余，把 $1024 \times 1024 \times 3$ 图像空间下采样 8 倍压缩为 $128 \times 128 \times 4$ 紧凑潜张量 $z = \mathcal{E}(x)$，使二维空间网格点数缩减为原来的 1/64，自注意力二次方计算开销随之下降 $64^2 = 4096$ 倍；第二阶段完全在低维潜空间内训练扩散或流匹配主干，采样完成后仅调用一次解码器 $\mathcal{D}(z_0)$ 即可还原高清像素。在文本或类别条件 $c$ 控制上，无分类器引导（classifier-free guidance，简称 CFG）省去额外带噪图像分类器，训练单个条件网络 $\epsilon_\theta(x_t, t, c)$ 时随机以 $10\%$ 至 $20\%$ 的概率将条件 $c$ 置为空占位符 $\varnothing$，推理时按引导尺度 $w > 1$（典型取值 3.0 至 7.5）沿条件分数与无条件分数的差值方向线性外推

$$\hat{\epsilon}_\theta(x_t, t, c) = \epsilon_\theta(x_t, t, \varnothing) + w \cdot \big(\epsilon_\theta(x_t, t, c) - \epsilon_\theta(x_t, t, \varnothing)\big)$$

增大引导尺度 $w$ 会将生成概率质量集中推向高条件置信度模式，以适度收敛边缘多样性换取显著的语义契合度与画面锐度提升；若需叠加人体骨骼姿态、建筑线稿或深度图等空间几何约束，ControlNet 可冻结预训练主干并通过零初始化卷积（zero convolution）旁路渐进注入空间控制特征。函数 `ddim_cfg_reverse_step` 串联了 CFG 外推与确定性 DDIM 单步去噪更新。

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

横向对比现代生成基础模型，自回归离散词元序列生成天然契合自然语言与代码并支持键值缓存（KV cache）增量推理，但直接建模二维连续视觉信号时受限于离散矢量量化损耗与单向光栅扫描顺序；掩码离散扩散（masked discrete diffusion）在离散词表上按比例随机掩盖词元并在反向每步利用双向注意力并行解锁一批高置信度位置，兼顾全局双向上下文感知与任意片段填充编辑；连续潜空间流匹配则直接在连续向量流形上执行双向全局速度场积分，在高清图像、长视频、音频与分子三维坐标合成上具备突出的连续保真度（统一多模态架构详见 6.2.6）。依托该底座，确定性 DDIM 反演配低秩微调（DreamBooth）支撑主体保真图像编辑，分数蒸馏采样（score distillation sampling，简称 SDS）与三维原生潜空间流匹配驱动三维资产生成，条件流匹配配多周期对抗神经声码器（HiFi-GAN）实现数秒参考音频下的零样本自然语音合成。

## 隐式表示、均衡不动点求导与可微优化

除隐式概率采样外，“隐式模型”（implicit models）在现代深度学习中更核心地指向脱离离散空间网格存储与固定深度显式展开计算图的建模范式，沿着连续坐标场表征、能量平衡态动力学与隐式均衡优化层三个层次递进展开，前两类机制如下图所示。

![隐式神经表示将连续空间坐标映射为物理场量的感知机架构，以及能量模型借助对比散度与朗之万动力学塑造低能平衡谷的机制。](fig/inr_ebm_dynamics.svg){width=92%}

在三维视觉与偏微分方程科学计算中，若用 $1024^3$ 稠密三维体素网格显式存储 4 通道单精度浮点物理属性，仅单个静态场景就需要占用 $16\text{ GiB}$ 内存，空间开销随分辨率立方级膨胀。隐式神经表示（implicit neural representation，简称 INR，典型代表包括神经辐射场 NeRF 与正弦周期激活坐标网络 SIREN）彻底抛弃离散空间网格，直接训练一个紧凑的多层感知机 $F_\theta: \mathbb{R}^m \to \mathbb{R}^k$，将连续空间查询坐标 $(x, y, z)$（配合多频傅里叶位置编码 $\gamma(p) = [\sin(2^k \pi p), \cos(2^k \pi p)]$ 以克服普通感知机的低频谱偏置）映射为该点处的体密度、视角辐射颜色或有向距离函数（signed distance function，简称 SDF，以零等值面 $\{x \mid F_\theta(x) = 0\}$ 隐式定义光滑三维曲面）。整座连续三维场景由此压缩进不足 $2\text{ MiB}$ 的固定网络权重 $\theta$ 之中，内存开销与空间采样分辨率彻底解耦，并支持对输入坐标直接调用自动微分求取精确表面法向量 $\nabla_x F_\theta(x)$ 及物理散度拉普拉斯算子。

在概率动力学层次上，开篇引入的能量模型（energy-based model，简称 EBM）学习标量势能网络 $E_\theta(x)$，将高概率真实数据流形隐式定义为能量地形上的低能平衡谷。对比散度（contrastive divergence，简称 CD）算法将对数似然梯度拆写为正负两相能量梯度之差 $\nabla_\theta \ln p_\theta(x) = -\nabla_\theta E_\theta(x) + \mathbb{E}_{\tilde{x} \sim p_\theta}[\nabla_\theta E_\theta(\tilde{x})]$，其中负相样本 $\tilde{x}$ 通过沿能量负梯度方向迭代执行带高斯热噪声的朗之万蒙特卡洛动力学（Langevin Monte Carlo）$\tilde{x}_{k+1} = \tilde{x}_k - \frac{\eta}{2} \nabla_x E_\theta(\tilde{x}_k) + \sqrt{\eta} \, \xi_k$（$\xi_k \sim \mathcal{N}(0, I)$）滑向当前低能谷获得，在训练中持续压低真实样本处的势能并抬高伪样本驻留处的虚假低谷，直至能量场稳态平衡分布与真实数据流形重合。

将这种“由平衡态方程隐式决定输出”的思想直接注入神经网络层算子，便形成隐式深度学习层（implicit deep learning layers）[^616-implicit]。传统显式层按固定层数 $L$ 逐步展开前向计算 $z^{(l)} = f_\theta^{(l)}(z^{(l-1)})$ 并缓存每层激活，而隐式层直接规定输入 $x$ 与输出 $z^\star$ 应当满足的平衡或最优性方程 $g_\theta(z^\star, x) = 0$，将前向数值求根器与反向解析求导彻底解耦，其激活显存与反向计算图同显式展开的对比如下图所示。

[^616-implicit]: 神经常微分方程与伴随灵敏度求导由 Ricky T. Q. Chen 等人于 2018 年提出（NeurIPS）；深度均衡模型由 Shaojie Bai、J. Zico Kolter 与 Vladlen Koltun 于 2019 年提出（《Deep Equilibrium Models》，NeurIPS）；可微二次规划层 OptNet 由 Brandon Amos 与 J. Zico Kolter 于 2017 年提出（ICML）；J. Zico Kolter、David Duvenaud 与 Matt Johnson 在 NeurIPS 2020 教程《Deep Implicit Layers》中系统梳理了隐函数求导统一框架。

![显式展开多层计算图的线性激活显存缓存对比深度均衡层与可微优化层依托隐函数定理实现的常数显存一步线性求导。](fig/deq_implicit.svg){width=92%}

当 6.1.4 残差网络递推式 $z^{(l+1)} = z^{(l)} + h_\theta(z^{(l)}, l)$ 的步长趋向无穷小时，离散残差堆叠过渡为连续时间的神经常微分方程（neural ordinary differential equation，简称 Neural ODE）$\frac{\mathrm{d}z(t)}{\mathrm{d}t} = h_\theta(z(t), t)$，前向推理交由自适应步长龙格-库塔（Runge-Kutta）求解器按误差容限动态分配函数评估次数，反向传播则从终态逆向积分一条连续伴随灵敏度常微分方程（adjoint sensitivity ODE），无需保存前向中间试探步即可在常数显存下求取参数梯度。

若在每步持续注入输入特征 $x$ 的权重共享变换 $z^{(k+1)} = f_\theta(z^{(k)}, x)$ 中令迭代深度 $k \to \infty$，当算子局部收缩时隐藏状态将收敛至平衡不动点 $z^\star$。深度均衡模型（deep equilibrium model，简称 DEQ）直接把无穷深权重共享网络的极限输出定义为非线性均衡根方程的隐式解

$$z^\star = f_\theta(z^\star, x), \quad g_\theta(z^\star, x) = f_\theta(z^\star, x) - z^\star = 0$$

由于层输出仅取决于平衡点 $z^\star$ 本身而与求根轨迹无关，DEQ 在前向传播时完全脱离自动微分框架，直接调用布罗伊登拟牛顿法（Broyden's method）或安德森加速（Anderson acceleration）等黑盒求根器快速逼近 $\|f_\theta(z^\star, x) - z^\star\|_2 < \varepsilon$，求根途中的数十步临时状态随用随弃，显存中仅保留唯一一份平衡态张量 $z^\star$。反向传播则直接对平衡恒等式 $z^\star(\theta, x) = f_\theta(z^\star(\theta, x), x)$ 运用多元微积分隐函数定理（implicit function theorem，简称 IFT），在平衡点处雅可比矩阵 $I - J_{f, z^\star}$（记 $J_{f, z^\star} = \frac{\partial f_\theta(z^\star, x)}{\partial z^\star}$）可逆时，对等式两端关于自变量 $(\cdot)$（取参数 $\theta$ 或输入 $x$）求全导数

$$\frac{\mathrm{d} z^\star}{\mathrm{d} (\cdot)} = \frac{\partial f_\theta(z^\star, x)}{\partial z^\star} \frac{\mathrm{d} z^\star}{\mathrm{d} (\cdot)} + \frac{\partial f_\theta(z^\star, x)}{\partial (\cdot)} \implies \frac{\mathrm{d} z^\star}{\mathrm{d} (\cdot)} = \left(I - J_{f, z^\star}\right)^{-1} \frac{\partial f_\theta(z^\star, x)}{\partial (\cdot)}$$

给定上游损失传来的列向量梯度 $\nabla_{z^\star} \mathcal{L} = \left(\frac{\partial \mathcal{L}}{\partial z^\star}\right)^\top$，算法绝不显式构造并求逆高维矩阵 $I - J_{f, z^\star}$，只需引入与状态同维度的伴随列向量 $u^\star$，求解一次线性代数方程组

$$\left(I - J_{f, z^\star}^\top\right) u^\star = \nabla_{z^\star} \mathcal{L}$$

在反向模式自动微分（见 6.1.2）中，矩阵转置乘向量 $J_{f, z^\star}^\top u$ 恰为在唯一暂存点 $z^\star$ 处对单层函数 $f_\theta(z^\star, x)$ 调用一次常规向量与雅可比矩阵乘积（vector-Jacobian product，简称 VJP）。配合免矩阵克雷洛夫子空间迭代求解器执行十余次廉价单层 VJP 解出 $u^\star$ 后，再左乘单步偏导即可直接拿到精确参数梯度 $\nabla_\theta \mathcal{L} = \left(\frac{\partial f_\theta(z^\star, x)}{\partial \theta}\right)^\top u^\star$ 与输入梯度 $\nabla_x \mathcal{L} = \left(\frac{\partial f_\theta(z^\star, x)}{\partial x}\right)^\top u^\star$。相比显式展开 80 层必须缓存 80 份中间激活张量的 $O(L)$ 内存消耗，DEQ 将训练激活显存彻底压缩为与前向迭代步数无关的常数级 $O(1)$。函数 `deq_fixed_point_and_ift_grad` 针对非线性均衡层 $z^\star = \tanh(W z^\star + x)$ 完整实现了无轨迹求根与隐函数定理一步线性求解求导，其梯度与显式展开 80 层逐层反向回传的结果在 $10^{-12}$ 双精度浮点精度内完全吻合。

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

同一套隐函数求导法则还将深度学习拓展至严格服从硬约束的可微凸优化层（differentiable optimization layers）。在机器人关节力矩控制、电网潮流调度与守恒律科学计算中，软惩罚项无法确保网络预测百分之百满足物理安全边界。以 OptNet 为代表的可微优化层将层输出定义为系数由前序网络预测的严格凸二次规划（quadratic program，简称 QP）唯一最优解

$$z^\star = \arg\min_{z} \; \frac{1}{2} z^\top Q_\theta(x) z + q_\theta(x)^\top z \quad \text{s.t.} \quad A_\theta(x) z = b_\theta(x), \;\; G_\theta(x) z \le h_\theta(x)$$

前向传播调用原对偶内点法算出满足全部硬约束的最优原变量 $z^\star$ 及拉格朗日对偶乘子 $(\nu^\star, \lambda^\star)$；在最优解处，原对偶变量严格满足卡鲁什-库恩-塔克最优性条件（Karush-Kuhn-Tucker conditions，简称 KKT 条件），即拉格朗日驻点方程 $Q z^\star + q + A^\top \nu^\star + G^\top \lambda^\star = 0$、等式约束可行性 $A z^\star - b = 0$ 与互补松弛方程 $\operatorname{diag}(\lambda^\star)(G z^\star - h) = 0$。对这组 KKT 隐式方程直接施加隐函数定理求全微分，反向传播便转化为求解一次直接复用前向内点法矩阵分解因子的线性 KKT 方程组，让任务损失梯度无缝穿过凸规划求解器去端到端训练目标与约束参数。

至此，6.1“深度学习基础”从统计风险最小化、计算图反向传播自动微分与现代自适应优化器出发，历经面向网格、序列与图拓扑的时空归纳偏置算子，最终在本小节汇入高维流形概率生成模型与常数显存隐式均衡优化层，拼齐了现代深度神经网络的底层算法基石。从下一节 6.2“大模型算法”开始，自回归链式概率分解、连续潜空间向量场流匹配与高效显存梯度求导将在十亿至万亿参数规模的 Transformer 统一架构上深度交汇，进一步展开架构演进与缩放定律、硬件感知高效注意力、指令微调与偏好对齐、强化学习推理以及统一多模态基础模型。

## 参考来源

| 来源文献或课程讲义 | 核心贡献与对应知识点 |
| --- | --- |
| Diederik P. Kingma, Max Welling, *Auto-Encoding Variational Bayes* (ICLR 2014) | 摊销变分推断、证据下界 ELBO 分解与连续潜变量重参数化梯度估计器 |
| Ian Goodfellow et al., *Generative Adversarial Nets* (NeurIPS 2014); Martin Arjovsky et al., *Wasserstein GAN* (ICML 2017); Ishaan Gulrajani et al., *Improved Training of Wasserstein GANs* (NeurIPS 2017) | 双网络极小极大零和博弈、低维流形分离下 JS 散度饱和机理与 1-利普希茨梯度惩罚 |
| Jonathan Ho, Ajay Jain, Pieter Abbeel, *Denoising Diffusion Probabilistic Models* (NeurIPS 2020); Yang Song et al., *Score-Based Generative Modeling through Stochastic Differential Equations* (ICLR 2021) | 前向马尔可夫链一步闭式加噪、噪声预测简化目标与对数密度分数匹配统一框架 |
| Yaron Lipman et al., *Flow Matching for Generative Modeling* (ICLR 2023); Xingchao Liu et al., *Flow Straight and Fast: Learning to Generate and Transfer Data with Rectified Flow* (ICLR 2023); Robin Rombach et al., *High-Resolution Image Synthesis with Latent Diffusion Models* (CVPR 2022) | 连续时间常微分方程直线流匹配、潜空间感知压缩扩散与无分类器引导可控生成 |
| Ben Mildenhall et al., *NeRF: Representing Scenes as Neural Radiance Fields for View Synthesis* (ECCV 2020); Yann LeCun et al., *A Tutorial on Energy-Based Learning* (2006) | 连续空间坐标隐式神经表示场映射网络、能量模型对比散度与朗之万平衡态动力学 |
| J. Zico Kolter, David Duvenaud, Matt Johnson, *Deep Implicit Layers: Neural ODEs, Deep Equilibrium Models, and Beyond* (NeurIPS 2020 Tutorial); Shaojie Bai et al., *Deep Equilibrium Models* (NeurIPS 2019); Brandon Amos, J. Zico Kolter, *OptNet: Differentiable Optimization as a Layer in Neural Networks* (ICML 2017) | 深度均衡层不动点求根、隐函数定理常数级激活显存反向求导与可微凸二次规划层 |
