# 密码学与安全协议

当受保护的数据与计算驻留在单台受控主机的可信计算基（Trusted Computing Base，简称 TCB，指一旦失效便危及全局安全目标的最小软硬件与固件集合）之内时，处理器硬件特权级与操作系统内核能够对每一次跨界访存和系统调用实施强制仲裁。一旦报文离开网卡驶入由数十个自治域路由器、海底光缆与公共无线基站串联的开放互联网，本地权限检查便失去管辖能力。在多列夫-姚威胁模型（Dolev-Yao Threat Model，指假设主动对手完全控制公共链路、可任意窃听、丢弃、篡改、重放与注入报文，但受限于概率多项式时间算力而无法暴力穷举底层数学难题的威胁假设）下，构建跨网安全信道面临三重核心矛盾。对称分组密码虽能在单核跑出数十吉比特每秒的吞吐率，却无法在陌生节点间预先共享密钥，且单纯机密性加密无法察觉密文按位翻转篡改；非对称公钥密码解决了无预共享信道下的密钥协商与可验证数字签名，却付出比对称硬件指令高两至三个数量级的代数运算开销；现代安全信道唯有将关联数据认证加密、公钥基础设施证书链、证书透明度审计以及具备前向保密的传输层安全协议 1.3 版握手严密组合，才能将对物理链路的信任收缩为对短密钥的信任，并赶在容错量子计算机运行 Shor 算法攻破离散对数与大数分解假设之前完成向后量子格密码的混合迁移。

## 对称分组工作模式与关联数据认证加密

现代密码工程严格遵循柯克霍夫原则（Kerckhoffs's Principle，指加密、哈希与签名算法的全部数学规范与实现代码均向攻击者完全公开，安全性唯独建立在高熵秘密密钥保密性之上的设计准则）。算法公开便于全球学界持续开展密码分析以淘汰脆弱结构，且终端密钥外泄时只需轮换 16 至 32 B 短密钥即可恢复安全。保密强度的信息论基准源自 Claude Shannon 于 1949 年证明的一次性密码本（One-Time Pad，简称 OTP，指用与明文等长且终生仅用一次的真随机比特流同明文按位异或输出密文 $C = M \oplus K$ 的方案）完美保密定理[^914-shannon-secrecy-1949]；即便对手算力无穷，密文也不泄露明文的任何统计信息，但密钥须与数据量一比一等长而难以在高速网络预先分发。

实用密码学转向计算不可区分性（Computational Indistinguishability，指概率多项式时间观察者无法以显著优势区分算法输出与真随机比特流的统计性质），用 128 或 256 比特短种子密钥生成伪随机序列。对称体系的基础是分组密码（Block Cipher，指在密钥 $K$ 控制下将定长明文块双射变换为等长密文块的原语），工业标准高级加密标准（Advanced Encryption Standard，简称 AES）分组宽度固定为 128 比特（16 B），支持 128、192 或 256 比特密钥，理论上建模为伪随机置换（Pseudorandom Permutation，简称 PRP，指未知密钥时其输入输出行为与均匀随机抽取的真随机双射置换不可区分）。现代处理器内置的常数时间指令（如 `AES-NI`）在提供每核数十吉比特每秒吞吐率的同时，消除了软件查表因访存地址依赖密钥比特而引发的缓存侧信道。

处理任意长度报文需借助分组工作模式（Mode of Operation）。电子密码本模式（Electronic Codebook，简称 ECB）对每个 16 B 分组独立执行 $C_i = E_K(M_i)$，相同明文块映射为相同密文块，直接暴露位图图像轮廓与重复字段分布。密码分组链接模式（Cipher Block Chaining，简称 CBC）引入公开随机初始化向量（Initialization Vector，简称 IV），令明文块先异或前一块密文再加密 $C_i = E_K(M_i \oplus C_{i-1})$；计数器模式（Counter Mode，简称 CTR）将同一密钥下绝不复用的一次性随机数（Number used once，简称 Nonce）$N$ 与递增块序号 $i$ 拼接加密为伪随机密钥流 $\text{KS}_i = E_K(N \parallel i)$，再输出 $C_i = M_i \oplus \text{KS}_i$，省去填充且支持全并行预计算。

然而单纯机密性加密完全不提供完整性保护，主动对手无需知晓密钥即可对密文实施受控篡改，其按位翻转机理与认证加密防线如下图所示。

![无完整性保护的流式加密遭受主动对手按位翻转篡改的机理，以及关联数据认证加密绑定明文包头并在解密前按常数时间核验标签的防线。](fig/aead_bitflip_guard.svg){width=92%}

CTR 等流式异或加密具有天然的按位延展性。设加密划拨指令固定偏移处为已知格式 `"PAY 100 USD"`，在途对手构造仅在字符 `'1'` 字节处取 `'1' \oplus '9'`、其余为零的掩码 $\Delta$，将密文改写为 $C' = C \oplus \Delta$；接收端解密算出的明文变为

$$M' = C' \oplus \text{KS}(K, N) = (M \oplus \text{KS}(K, N) \oplus \Delta) \oplus \text{KS}(K, N) = M \oplus \Delta$$

金额在毫无告警的情况下被静默篡改为 `"PAY 900 USD"`。无认证 CBC 同样脆弱，若服务端因末尾补齐字节非法与业务语法错误返回略有差异的状态或耗时，对手即可发起填充预言攻击（Padding Oracle Attack，指借填充是否合法的二元反馈逐字节递交变异密文逆向还原整段明文的选择密文攻击）。

抵御篡改须结合消息认证码（Message Authentication Code，简称 MAC，指用共享认证密钥为报文生成定长防伪标签以校验完整性与真实性的原语）。基于哈希的消息认证码（Hash-based Message Authentication Code，简称 HMAC）通过内外两层密钥异或封装哈希函数以免疫长度扩展漏洞；接收端必须使用耗时与不匹配位置无关的常数时间比对函数（如 `hmac.compare_digest`）阻断逐字节猜标签的计时侧信道，并遵循“先加密后认证”（Encrypt-then-MAC）顺序，在触碰解密逻辑前先核验密文标签。现代协议统一采用原生融合两者的关联数据认证加密（Authenticated Encryption with Associated Data，简称 AEAD，指单次调用同时保护密文机密性、密文完整性及明文关联包头完整性的原语）[^914-rogaway-aead-2002]，将明文路由与连接包头作为关联数据（Associated Data，简称 AAD）一并纳入标签计算，主力标准为硬件加速的伽罗瓦计数器模式（Galois/Counter Mode，简称 AES-GCM）与纯软件常数时间算法 ChaCha20-Poly1305。

使用流式计数器 AEAD 时，同一密钥 $K$ 下绝对禁止重复使用随机数 $N$ 哪怕一次，违规后果如下图所示。

![同一对称密钥下对两段报文重复使用随机数导致伪随机密钥流在密文异或中彻底抵消，并在伽罗瓦计数器模式中暴露有限域认证子密钥的机理。](fig/nonce_reuse_cancel.svg){width=92%}

一旦虚拟机快照回滚、进程调用 `fork` 后共享随机数状态或写死常量导致两段明文 $M_1, M_2$ 复用同一对 $(K, N)$，对手将截获密文直接异或即可消去相同密钥流：

$$C_1 \oplus C_2 = (M_1 \oplus \text{KS}(K, N)) \oplus (M_2 \oplus \text{KS}(K, N)) = M_1 \oplus M_2$$

由已知固定协议首部 $M_1$ 即可剥离出机密明文 $M_2$；在 AES-GCM 中复用 Nonce 还会令两枚标签构成多项式方程暴露有限域认证子密钥 $H$，使对手得以伪造任意报文标签。有状态连接通常以严格递增的 64 位序号构造确定性 96 位 Nonce，无状态随机场景则选用 192 位大随机数的 XChaCha20-Poly1305 或抗误用的 AES-GCM-SIV。先加密后认证的 `aead_seal` 与常数时间验签解封 `aead_open` 实现如下所示。

```python
def aead_seal(master_key: bytes, nonce: bytes, plaintext: bytes, aad: bytes) -> tuple[bytes, bytes]:
    """采用先加密后认证范式封装明文并绑定关联包头，禁止在同一密钥下复用随机数。"""
    enc_k, mac_k = _aead_subkeys(master_key)
    ciphertext = xor_bytes(plaintext, _ctr_keystream(enc_k, nonce, len(plaintext)))
    tag = _aead_tag(mac_k, nonce, aad, ciphertext)
    return ciphertext, tag


def aead_open(master_key: bytes, nonce: bytes, ciphertext: bytes, aad: bytes, tag: bytes) -> bytes | None:
    """按常数时间核验认证标签，任何密文或关联包头篡改均在解密前立即拒绝。"""
    enc_k, mac_k = _aead_subkeys(master_key)
    if not hmac.compare_digest(tag, _aead_tag(mac_k, nonce, aad, ciphertext)):
        return None
    return xor_bytes(ciphertext, _ctr_keystream(enc_k, nonce, len(ciphertext)))
```

## 密码学哈希生日碰撞界与公钥混合体系

密码学哈希函数（Cryptographic Hash Function，指无需密钥即可将任意长字节串确定性压缩为 $n$ 比特紧凑摘要的单向函数）需依次满足三项安全性质：给定摘要 $y$ 难以逆推原像 $m$ 的抗原像性（通用穷举代价 $\Theta(2^n)$）、给定文件 $m_1$ 难以寻找等摘要异文 $m_2$ 的抗第二原像性（代价 $\Theta(2^n)$），以及允许自由成对构造仍难以找出任意 $H(m_1) = H(m_2)$ 异文对的抗碰撞性。抗碰撞上界受生日悖论（Birthday Paradox，指容量 $M$ 均匀空间仅需约 $\sqrt{M}$ 次采样即高概率出现重复值的统计规律）支配。设在容量 $2^n$ 摘要空间独立随机求值 $q$ 次，两两无碰撞概率在 $i \ll 2^n$ 下满足 $1 - x \approx e^{-x}$ 近似：

$$P_{\text{no-coll}}(n, q) = \prod_{i=1}^{q-1} \left(1 - \frac{i}{2^n}\right) \approx \exp\left(-\frac{q(q - 1)}{2 \cdot 2^n}\right)$$

令碰撞概率 $1 - P_{\text{no-coll}} = 0.5$，解得突破 $50\%$ 碰撞概率的求值阈值为

$$q_{0.5} \approx \sqrt{2 \ln 2 \cdot 2^n} \approx 1.1774 \times 2^{n/2}$$

因此 $n$ 比特哈希的抗碰撞强度上限仅为 $n/2$ 比特。128 比特 MD5 早已在秒级被构造碰撞；160 比特 SHA-1 于 2017 年被以约 $2^{63.1}$ 次求值构造出同摘要异容 PDF 文档[^914-stevens-shattered-2017]而遭淘汰。匹配 128 比特对称强度须采用输出至少 256 比特（碰撞界 $2^{128}$）的 SHA-256、海绵结构 SHA-3 或 BLAKE3。同时无密钥裸哈希不可替代 MAC（对手改明文后可重算公开摘要），高速哈希亦不可裸存口令（须配独立盐值与内存困难慢哈希 Argon2id）。核算精确碰撞概率与生日近似的实现如下所示。

```python
def birthday_collision_prob(output_bits: int, queries: int) -> tuple[float, float]:
    """返回 n 比特输出哈希在 q 次独立随机求值下的精确碰撞概率与生日近似碰撞概率。"""
    if queries <= 1:
        return 0.0, 0.0
    approx_exp = math.ldexp(float(queries * (queries - 1)), -(output_bits + 1))
    approx_p = 1.0 if approx_exp > 700.0 else 1.0 - math.exp(-approx_exp)
    if output_bits <= 32 and queries <= (1 << output_bits):
        space = float(1 << output_bits)
        log_no_coll = sum(math.log1p(-i / space) for i in range(1, queries))
        exact_p = 1.0 - math.exp(log_no_coll)
    else:
        exact_p = 1.0 if output_bits <= 32 else approx_p
    return exact_p, approx_p
```

为破解陌生节点间无预共享信道及 $K$ 台主机两两预置对称密钥需维护 $K(K-1)/2$ 把密钥的死结，Whitfield Diffie 与 Martin Hellman 于 1976 年创立公钥密码学（Public-Key Cryptography，指将密钥拆分为公开公钥与独享私钥、借单向陷门难题实现公开信道协商与可公开验签的体系）[^914-diffie-hellman-1976]。迪菲-赫尔曼密钥交换（Diffie-Hellman Key Exchange，简称 DH）在公开素数模 $p$ 与素数阶子群生成元 $g$ 上运行：两端分别秘密抽取 $x, y$ 并公开交换 $X = g^x \bmod p$ 与 $Y = g^y \bmod p$，各自算出一致秘密 $Z = Y^x \bmod p = X^y \bmod p = g^{xy} \bmod p$；被动窃听者受限于离散对数问题（Discrete Logarithm Problem，简称 DLP）无法由公开模幂反推私密指数。现代协议迁移至临时椭圆曲线迪菲-赫尔曼交换（Ephemeral Elliptic-Curve Diffie-Hellman，简称 ECDHE，如 X25519），仅用 32 B 公钥即达到 384 B（3072 比特）素数域模幂同等的 128 比特经典安全强度。

由于公钥高精度代数运算比硬件 AES-GCM 慢两至三个数量级且输入长度受限，真实系统均采用混合加密（Hybrid Encryption）架构，其数据流向如下图所示。

![公钥密钥封装机制跨公网安全传递短对称会话密钥、再交由对称认证加密高速封装大体积业务数据流的混合加密架构。](fig/hybrid_kem_dem.svg){width=92%}

以基于大合数分解陷门的 RSA 为例，生产代码严禁直接调用具有确定性与乘法同态延展性的裸公式 $c = m^e \bmod N$，必须配合随机化填充 RSA-OAEP 或现代密钥封装机制（Key Encapsulation Mechanism，简称 KEM，指用接收方公钥随机生成并安全封装一把定长对称会话密钥的原语），再将该 32 B 会话密钥交由充当数据封装机制（Data Encapsulation Mechanism，简称 DEM）的高速对称 AEAD 加密吉字节级业务流。与之互补的数字签名（Digital Signature，如 RSA-PSS、椭圆曲线数字签名算法 ECDSA 与 Ed25519）由发送方用私钥签署摘要、接收方用公钥独立核验。落地时须严防两类隐患：一是 ECDSA 签名内部临时随机数 $k$ 一旦在不同消息间重复，对手联立两组公开签名即可由初等线性同余解出长期私钥，故优先选用确定性派生内部随机数的 Ed25519；二是签名仅证明历史来源真实性而不含时间新鲜性，防旧签名报文重放须由协议层注入随机挑战或序号。

## 量子计算冲击与后量子格密码混合迁移

支撑传统公钥体系的大数分解与离散对数假设正面临容错量子计算的代际冲击，量子算法对两类原语的不对称影响及混合过渡方案如下图所示。

![Grover 与 Shor 量子算法对对称原语和数论公钥原语的不对称冲击，以及拼接经典椭圆曲线与后量子模格共享秘密的混合密钥协商架构。](fig/pqc_hybrid_budget.svg){width=92%}

针对对称密码与哈希函数，Grover 量子搜索最多仅提供平方根级加速（将 $2^k$ 次穷举降至约 $2^{k/2}$ 次查询），采用 AES-256 与 SHA-256 即可稳守 $2^{128}$ 量级抗量子裕度。然而 Shor 量子周期查找算法能在量子多项式时间内直接攻破大数分解与阿贝尔群离散对数，令 RSA、DH、ECDHE、ECDSA 与 Ed25519 全线失效；且对手今日即可截获归档传统 ECDHE 保护的高价值密文，待十余年后容错量子计算机建成再回溯破译，构成紧迫的“先收割、后解密”威胁。

美国国家标准与技术研究院于 2024 年正式颁布首批后量子密码学（Post-Quantum Cryptography，简称 PQC，指运行于经典计算机但可抵御已知量子算法攻击的新一代公钥标准）规范[^914-nist-pqc-2024]，主力方案依托高维格上的模格带误差学习问题（Module Learning With Errors，简称 Module-LWE，指在多项式环矩阵上给定混入小噪声向量的线性方程组 $A \mathbf{s} + \mathbf{e} = \mathbf{b}$，容错量子计算机亦难以还原秘密向量 $\mathbf{s}$），涵盖模格密钥封装机制（Module-Lattice-Based Key-Encapsulation Mechanism，简称 ML-KEM，FIPS 203）、模格数字签名算法（Module-Lattice-Based Digital Signature Algorithm，简称 ML-DSA，FIPS 204）及纯哈希无状态签名 SLH-DSA（FIPS 205）。对标 128 比特经典安全强度（及第三安全等级抗量子强度）的跨代际原语通信尺寸对比如下表所示。

| 原语类别与代表标准 | 底层困难问题或结构 | 公钥尺寸 | 协商密文或签名尺寸 | 量子安全评估与协议部署特征 |
| --- | --- | --- | --- | --- |
| AES-256-GCM | 对称分组伪随机置换 | 无公钥（32 B 对称密钥） | 16 B 认证标签增量 | 抗 Grover 平方根搜索，高速数据流主力 |
| SHA-256 / SHA-3-256 | 单向压缩或海绵置换 | 无密钥 | 32 B 定长消息摘要 | 经典碰撞界 $2^{128}$ 次，抗量子哈希底座 |
| X25519（ECDHE） | 椭圆曲线离散对数 | 32 B | 32 B 对端临时公钥 | 紧凑高效，受 Shor 量子算法多项式威胁 |
| Ed25519（数字签名） | 扭曲爱德华曲线离散对数 | 32 B | 64 B 数字签名 | 确定性随机数高速验签，受 Shor 算法威胁 |
| RSA-3072 | 大合数质因数分解 | 384 B | 384 B 密文或签名 | 私钥运算慢且尺寸偏大，受 Shor 算法威胁 |
| ML-KEM-768（FIPS 203） | 模格带误差学习 Module-LWE | 1184 B | 1088 B 封装密文 | 抗量子密钥封装主力，双向交换共 2272 B |
| ML-DSA-65（FIPS 204） | 模格带误差学习与短整数解 | 1952 B | 3309 B 数字签名 | 抗量子签名主力，三级证书链逾 13 KB |

由表中账本可推出两项核心网络工程结论。其一，将经典 X25519（双向共 64 B）升级为混合密钥协商 X25519MLKEM768（上行 $32 + 1184 = 1216\text{ B}$，下行 $32 + 1088 = 1120\text{ B}$，合计 2336 B）虽增大约 36.5 倍，单向 1.2 KB 载荷仍可装入单个 1500 B 以太网最大传输单元与 TCP 初始拥塞窗口（约 14.6 KB）之内而不增加握手往返；两端拼接两路秘密统一派生会话密钥，只要椭圆曲线与高维格中任一底座未破即绝对保密，故主流浏览器与云网关已默认开启混合协商。其二，含中间证书、叶证书与握手签名的三级认证链在 Ed25519 下不足 400 B，换成纯 ML-DSA-65 后仅两张公钥加三枚签名即达 $2 \times 1952 + 3 \times 3309 = 13{,}831\text{ B}$，逼近初始拥塞窗口上限，推动了证书链压缩与预置中间机构公钥缓存等传输层优化。

## 中间人劫持、公钥基础设施与证书透明度

原语坚固并不等同于协议安全。无身份认证的纯 DH 交换在主动中间人攻击（Man-in-the-Middle Attack，简称 MitM，指控制转发路径的对手同时拦截两端报文并双向冒充对端实施透明拆包窃听与篡改的攻击）面前会彻底失守，其劫持过程如下图所示。

![主动中间人双向拦截并替换纯迪菲-赫尔曼公开模幂，同客户端与真实服务端分别建立两把独立会话密钥实施透明拆包窃听和重封装的机理。](fig/dh_mitm_hijack.svg){width=92%}

公开模幂 $g^a \bmod p$ 与 $g^b \bmod p$ 不含任何主体身份烙印。主动中间人扣留两端模幂，改用自身私密指数 $m_1, m_2$ 向服务端发 $g^{m_1} \bmod p$、向客户端发 $g^{m_2} \bmod p$，令客户端算出 $K_1 = g^{a m_2} \bmod p$、服务端算出 $K_2 = g^{b m_1} \bmod p$，自己则同时握有 $K_1$ 与 $K_2$，得以用 $K_1$ 解开客户端密文篡改后再用 $K_2$ 重封装发往服务端。模拟该双向劫持的 `dh_mitm_intercept` 实现如下所示。

```python
def dh_mitm_intercept(a_priv: int, b_priv: int, m1_priv: int, m2_priv: int) -> dict[str, int]:
    """演示纯 Diffie-Hellman 无身份认证交换遭到主动中间人双向替换公钥并拆包劫持。"""
    a_pub, b_pub = pow(DH_G, a_priv, DH_P), pow(DH_G, b_priv, DH_P)
    m1_pub, m2_pub = pow(DH_G, m1_priv, DH_P), pow(DH_G, m2_priv, DH_P)
    client_key = pow(m2_pub, a_priv, DH_P)
    mitm_left_key = pow(a_pub, m2_priv, DH_P)
    server_key = pow(m1_pub, b_priv, DH_P)
    mitm_right_key = pow(b_pub, m1_priv, DH_P)
    return {
        "client_key": client_key,
        "mitm_left_key": mitm_left_key,
        "server_key": server_key,
        "mitm_right_key": mitm_right_key,
    }
```

铲除中间人替换空间需依靠将现实身份（如域名 `bank.example.com`）与公钥密码学绑定的公钥基础设施（Public Key Infrastructure，简称 PKI）。互联网 PKI 依托 X.509 数字证书构筑三级签名信任链，并结合公开默克尔树审计闭环运作，架构如下图所示。

![由离线根证书颁发机构经中间机构到网站短期叶证书的三级签名信任链，以及证书透明度依托公开只追加默克尔树日志监督违规签发的闭环。](fig/pki_ct_audit.svg){width=92%}

信任源头是系统根证书库预置的百余家根证书颁发机构（Certificate Authority，简称 CA，指核验申请者身份并签发绑定名称与公钥证书的受信任机构）自签名根公钥。根私钥硬件模块常年物理断网离线，仅定期为在线中间 CA 签发证书；网站通过自动化证书管理环境（Automatic Certificate Management Environment，简称 ACME）向中间 CA 证明域名控制权并获签叶证书。客户端沿“根 CA 验签中间 CA、中间 CA 验签叶证书”逐级校验签名并核对目标域名。

传统 PKI 存在两处系统短板。一是信任根木桶效应，本地信任的数百个 CA 均拥有无差别全局签发权，任一薄弱机构遭入侵（如 2011 年 DigiNotar 事件）即可被盗签任意域名假证书。二是私钥泄露后的吊销两难：证书吊销列表（Certificate Revocation List，简称 CRL）黑名单体积常膨胀至数十兆字节；在线证书状态协议（Online Certificate Status Protocol，简称 OCSP）实时向 CA 查验单张证书，既向第三方暴露用户实时浏览轨迹，又面临硬失败在 CA 抖动时致大面积断网、软失败被中间人屏蔽 OCSP 流量即轻易绕过的困境。

现代工程以“自动化极短期证书”配合证书透明度（Certificate Transparency，简称 CT，指强制将所有公开签发证书录入基于默克尔哈希树的公开只追加审计日志的监督架构）治本[^914-laurie-ct-2014]。一方面借 ACME 自动轮换将证书有效期从数年压缩至数十天乃至数天以收窄失窃窗口；另一方面强制 CA 签发时提交多家独立只追加默克尔树日志换取已签名证书时间戳（Signed Certificate Timestamp，简称 SCT）嵌入证书。浏览器拒收无多源合法 SCT 的证书，迫使任何冒名假证书唯有录入公开日志方能生效，而域名方实时扫描日志流即可在秒级捕获违规签发并联动吊销追责。

## 传输层安全握手、前向保密与抗重放窗口

锚定身份公钥后，传输层安全协议（Transport Layer Security，简称 TLS）在每次连接上组装认证、临时密钥协商与 AEAD 数据通道。2018 年定稿的 TLS 1.3（RFC 8446）[^914-rescorla-tls13-2018]彻底剔除了静态 RSA 密钥传输与无认证 CBC 等脆弱组件，其单次往返（1-RTT）握手时序与安全边界如下图所示。

![传输层安全协议 1.3 版在单次网络往返内完成临时公钥交换、完整转录哈希防降级签名与会话密钥派生的时序，以及前向保密即焚机制和零往返早数据重放禁区。](fig/tls13_1rtt_flow.svg){width=92%}

在第一趟上行报文中，客户端首包 `ClientHello` 直接携带高熵随机数 `client_random`、密码套件列表及临时公钥份额 `KeyShare` $X = g^x$。服务端生成 `server_random` 与临时密钥对 $(y, Y = g^y)$，当场算出临时共享秘密 $Z = X^y = g^{xy}$，送入基于哈希的先提取后扩展密钥派生函数（HMAC-based Extract-and-Expand Key Derivation Function，简称 HKDF）：先由 `HKDF-Extract` 将带代数偏置的群元素提纯为均匀伪随机主密钥，再由 `HKDF-Expand-Label` 混入累积握手摘要与方向标签派生双向隔离的握手 AEAD 密钥。从第二趟下行明文 `ServerHello` 之后紧接着的扩展 `EncryptedExtensions`、证书链 `Certificate`、私钥证明 `CertificateVerify` 到完结校验 `Finished` 均已处于 AEAD 密文保护之下。

为彻底阻断密码套件降级篡改，两端维护从首包首字节起按序累积全部握手报文的握手转录哈希（Transcript Hash）。服务端用长期证书私钥对完整转录哈希生成 `CertificateVerify` 数字签名，再用握手认证密钥发送 `Finished` 标签；在途对手若篡改首包套件列表哪怕 1 比特，两端转录哈希即因雪崩效应失配，客户端验签当场失败并掐断连接。核验通过后，客户端派生双向应用层流量密钥 `c2s_key` 与 `s2c_key`，在 1-RTT 发出客户端 `Finished` 与加密业务请求，同时两端即刻在内存中覆写销毁临时私钥 $x$ 与 $y$。绑定转录哈希的 1-RTT 握手实现如下所示。

```python
def tls13_1rtt_handshake(
    c_rand: bytes, s_rand: bytes, c_eph_x: int, s_eph_y: int,
    server_sk: int, cert_pk: int, trusted_pk: int,
    c_offer: bytes = b"TLS_AES_256_GCM", wire_offer: bytes | None = None,
) -> dict[str, bytes] | None:
    """模拟简化版 TLS 1.3 握手，用证书签名绑定完整转录哈希并通过 HKDF 派生会话密钥。"""
    c_pub, s_pub = pow(DH_G, c_eph_x, DH_P), pow(DH_G, s_eph_y, DH_P)
    srv_tr = _transcript_hash(c_rand, wire_offer or c_offer, c_pub, s_rand, s_pub, cert_pk)
    sig = schnorr_sign(server_sk, srv_tr)
    cli_tr = _transcript_hash(c_rand, c_offer, c_pub, s_rand, s_pub, cert_pk)
    if cert_pk != trusted_pk or not schnorr_verify(cert_pk, cli_tr, sig):
        return None
    shared_z = _int33(pow(s_pub, c_eph_x, DH_P))
    return {"transcript": cli_tr, "c2s_key": hkdf_expand_label(shared_z, cli_tr, b"c ap"),
            "s2c_key": hkdf_expand_label(shared_z, cli_tr, b"s ap")}
```

握手完成即焚毁临时私钥 $(x, y)$ 赋予了协议前向保密（Forward Secrecy，又称完美前向保密 Perfect Forward Secrecy，指每条会话由独立临时密钥派生流量密钥并在用毕即刻擦除临时私钥，确保长期私钥日后失窃亦无法回溯解密过往历史录播密文的性质）。传统 TLS 1.2 静态 RSA 用长期证书公钥直接加密预主密钥，一旦数年有效期的长期私钥外泄，过往录制的全部历史会话均被批量解密；而 TLS 1.3 长期私钥仅对现场转录哈希签名，与会话密钥无任何代数派生通路（长连接内还可通过 `KeyUpdate` 单向哈希棘轮步进流量密钥）。以单次往返 $\text{RTT} = 150\text{ ms}$ 的跨洋链路核算，传统 TCP（1-RTT）加 TLS 1.2（2-RTT）首包业务前共需 $3 \times 150\text{ ms} = 450\text{ ms}$ 且历史暴露率为 $100\%$；升级至 TCP 加 TLS 1.3（1-RTT）降至 $300\text{ ms}$（削减 $33.3\%$）且历史已结束会话暴露率降至 $0\%$；配合将传输参数与 `ClientHello` 合装首包的 QUIC 更压缩至单一 1-RTT 即 $150\text{ ms}$。

针对老客户重连，TLS 1.3 允许利用缓存的预共享密钥（Pre-Shared Key，简称 PSK）在发出 `ClientHello` 同时附带零往返早数据（Zero Round-Trip Time Early Data，简称 0-RTT）。由于发出时刻尚未混入本次会话的服务端新鲜随机挑战，对手可截获 0-RTT 密文向多台后端网关重复注入，故 0-RTT 严禁承载转账扣款等非幂等写操作，仅限幂等只读查询。推广到通用安全协议，防御重放攻击（Replay Attack，指截获合法历史认证报文并重新注入网络诱使重复执行的攻击）的新鲜性机制分为三类：第一类是有状态通道的单调递增序号与滑动窗口，TCP 上的 TLS 1.3 用隐式递增 64 位记录序号异或基值构造唯一 AEAD Nonce，而允许公网自然乱序的 UDP 协议（如 DTLS、IPsec ESP 与 WireGuard）在明文 AAD 中携带 64 位包序号 `seq`，接收端借最高序号 `max_seq` 与 $W$ 位位图在 $O(1)$ 位运算内放行窗口内未收乱序包并拦截过期包与重复包；第二类是初始认证阶段的 128 至 256 比特随机挑战响应，无需时钟同步但需 1-RTT 交互；第三类是单向首包认证采用的带容限同步物理时间戳 $|\,t_{\text{now}} - t_s\,| \le \Delta t$，但须防范网络时间同步遭劫持引发的时钟回拨。64 位滑动位图抗重放窗口的 `ReplayWindow` 实现如下所示。

```python
class ReplayWindow:
    """基于最高序号与滑动位图的抗重放校验器，容忍合法乱序并拦截重放与过期报文。"""

    def __init__(self, width: int = 64) -> None:
        self.width, self.max_seq, self.bitmap = width, 0, 0

    def accept(self, seq: int) -> bool:
        if seq <= 0 or (self.max_seq >= self.width and seq <= self.max_seq - self.width):
            return False
        if seq > self.max_seq:
            shift = seq - self.max_seq
            self.bitmap = ((self.bitmap << shift) | 1) & ((1 << self.width) - 1) if shift < self.width else 1
            self.max_seq = seq
            return True
        offset = self.max_seq - seq
        if (self.bitmap >> offset) & 1:
            return False
        self.bitmap |= 1 << offset
        return True
```

至此，从对称 AEAD、抗碰撞哈希、公钥混合加密与后量子模格迁移，到依托 PKI 证书透明度与 TLS 1.3 转录哈希构建具备前向保密和抗重放能力的安全信道，跨网点对点通信的密码学防线已完整闭合。当受保护数据需要长期托管在不可信的远端云存储介质上，或通信双方连路由元数据也须向观察者隐匿时，抗碰撞哈希树与分层认证加密将在下一小节进一步演化为可验证存储与多跳洋葱匿名通信，并在后续小节继续接受微结构硬件侧信道防护与协议形式化数学验证的检验。

[^914-shannon-secrecy-1949]: Claude E. Shannon 于 1949 年在《Bell System Technical Journal》发表奠基论文《Communication Theory of Secrecy Systems》，创立了密码学的信息论分析框架，严格证明了一次性密码本实现完美保密所需的密钥长度充要条件。

[^914-rogaway-aead-2002]: Phillip Rogaway 于 2002 年在第 9 届 ACM Conference on Computer and Communications Security（CCS）发表论文《Authenticated-Encryption with Associated-Data》，正式形式化定义了同时保护密文机密性、密文完整性与明文关联包头完整性的 AEAD 原语；AES-GCM 标准规范见美国国家标准与技术研究院（NIST）特别出版物 SP 800-38D。

[^914-stevens-shattered-2017]: Marc Stevens、Elie Bursztein、Pierre Karpman、Ange Albertini 与 Yarik Markov 于 2017 年在国际密码学顶会 CRYPTO 发表论文《The First Collision for Full SHA-1》，首次以约 $2^{63.1}$ 次哈希求值构造出完整 80 轮 SHA-1 算法的真实 PDF 文件碰撞实例。

[^914-diffie-hellman-1976]: Whitfield Diffie 与 Martin E. Hellman 于 1976 年在《IEEE Transactions on Information Theory》发表论文《New Directions in Cryptography》，首次提出公钥密码学思想与基于离散对数的公开信道密钥交换机制；Ronald L. Rivest、Adi Shamir 与 Leonard Adleman 随后于 1978 年在《Communications of the ACM》提出基于大整数分解陷门的 RSA 公钥加密与数字签名算法。

[^914-nist-pqc-2024]: 美国国家标准与技术研究院（NIST）于 2024 年 8 月正式颁布首批后量子密码联邦信息处理标准，包括基于模格带误差学习困难问题的密钥封装标准 FIPS 203（ML-KEM）、格基数字签名标准 FIPS 204（ML-DSA）以及无状态哈希数字签名标准 FIPS 205（SLH-DSA）。

[^914-laurie-ct-2014]: Ben Laurie 于 2014 年在《Communications of the ACM》发表综述《Certificate Transparency》（对应互联网标准 RFC 6962 与 RFC 9162），阐明了利用基于默克尔哈希树的公开只追加审计日志与已签名证书时间戳监督全球 CA 签发行为的架构。

[^914-rescorla-tls13-2018]: Eric Rescorla 于 2018 年主编发布互联网工程任务组（IETF）标准 RFC 8446《The Transport Layer Security (TLS) Protocol Version 1.3》，确立了强制临时密钥交换前向保密、完整握手转录哈希签名、HKDF 密钥派生树以及 1-RTT 与受限 0-RTT 握手的现代安全传输规范。

## 参考来源

| 来源类型 | 文献、标准或课程章节 | 核心技术内容与核实要点 |
| --- | --- | --- |
| 奠基论文 | Claude E. Shannon，《Communication Theory of Secrecy Systems》，Bell System Technical Journal，1949 年；Whitfield Diffie, Martin E. Hellman，《New Directions in Cryptography》，IEEE Transactions on Information Theory，1976 年 | 一次性密码本信息论完美保密界限、公钥密码学单向陷门思想以及基于有限域离散对数的公开信道密钥交换机制 |
| 经典教材 | Dan Boneh, Victor Shoup，《A Graduate Course in Applied Cryptography》（斯坦福大学公开教材 v0.6），2023 年；Jonathan Katz, Yehuda Lindell，《Introduction to Modern Cryptography》（第 3 版），CRC Press，2020 年 | 计算不可区分性、伪随机置换、先加密后认证安全性证明、生日悖论碰撞上界推导与密钥封装加数据封装混合加密体系 |
| 公开课程 | MIT 6.5660（原 6.858）《Computer Systems Security》与 UC Berkeley CS 161《Computer Security》密码学与网络协议讲义 | 分组密码工作模式误用分析、常数时间消息认证码校验、公钥基础设施信任根木桶短板以及传输层安全协议工程实践 |
| 原语规范 | Phillip Rogaway，《Authenticated-Encryption with Associated-Data》，ACM CCS，2002 年；NIST Special Publication 800-38D | 关联数据认证加密形式化安全定义、伽罗瓦计数器模式（AES-GCM）多项式认证构造与同一密钥下禁止随机数复用的边界规范 |
| 密码分析 | Marc Stevens 等，《The First Collision for Full SHA-1》，CRYPTO，2017 年 | 结合差分路径优化以约 $2^{63.1}$ 次哈希求值构造完整 80 轮 SHA-1 真实 PDF 碰撞实例，实证淘汰 160 比特旧摘要标准 |
| 协议标准 | Eric Rescorla，《The Transport Layer Security (TLS) Protocol Version 1.3》，IETF RFC 8446，2018 年；Ben Laurie，《Certificate Transparency》，CACM，2014 年（RFC 6962 / RFC 9162） | 1-RTT 临时椭圆曲线前向保密握手、完整转录哈希防降级签名、HKDF 密钥派生树、0-RTT 重放红线与公开默克尔树证书审计日志 |
| 后量子标准 | 美国国家标准与技术研究院（NIST），FIPS 203（ML-KEM）、FIPS 204（ML-DSA）与 FIPS 205（SLH-DSA），2024 年 | 抵御量子计算 Shor 算法的模格带误差学习（Module-LWE）密钥封装与数字签名参数规格及 X25519MLKEM768 混合密钥协商部署 |
