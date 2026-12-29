# 认证、访问控制与隔离

在多租户云平台与分布式微服务系统中，每一条跨越网络信任边界的外部请求都携带不可信字节流。正如 9.1.2 所揭示的那样，任何解析复杂协议报文、压缩归档或富媒体脚本的软件模块，都可能因一处缓冲区越界、整数截断或竞态窗口而被对手劫持指令流。面对单点代码难以彻底根除内存缺陷的现实，系统安全架构必须依次构筑三道防线：第一道防线跨越不可信信道核验“究竟是谁在发起请求”，在数据库脱库离线爆破与实时网络钓鱼威胁下守住身份真实性；第二道防线裁决“该主体获准对哪些客体执行何种操作”，落实最小权限并消除高权限服务被诱骗越权的隐患；第三道防线限定“代码一旦被攻破后破坏半径能被关在多小的沙箱里”，依托从进程内位掩码寻址、操作系统命名空间容器到虚拟机监控器的多层隔离边界，配合全局强制访问控制与语言级信息流约束，阻断攻击横向扩散与机密外泄。

## 口令加盐内存困难哈希与抗钓鱼通行密钥

当外部请求抵达 9.1.1 界定的信任边界入口时，参考监视器（reference monitor，不可绕过的访问仲裁核心）必须严格按序完成三项职责截然不同的动作。识别（identification）由请求方提交公开的身份标识符声明自身身份，如登录账户名、工号或电子邮箱，该声明本身不含任何秘密证明。身份认证（authentication，简称 AuthN）通过查验仅真实主体才具备的秘密或物理凭证核实身份声明的真伪。授权与访问控制（authorization and access control，简称 AuthZ）则在主体身份已获证实的前提下查询策略表，裁决该主体能否对目标客体执行读、写或执行操作。把认证误作授权会让任何已登录普通用户任意读写他人账单，跳过认证直接做访问控制则会令权限规则失去归属锚点。

认证凭证在工程上分为三个正交维度。第一维是“所知因素”（something you know），指驻留于用户记忆中的秘密字符序列，包括文本口令（password）与个人识别码（personal identification number，简称 PIN，短位数字口令），其部署零硬件成本，却受限于人类记忆熵低、跨站复用普遍以及键盘记录与欺诈网页骗取风险。第二维是“所持因素”（something you have），指用户随身持有的独立密钥载体，包括硬件安全密钥、智能卡以及运行基于时间的一次性口令（time-based one-time password，简称 TOTP，按共享种子与当前时间窗口派生短周期动态码）的手机安全芯片；远端攻击者即便猜中口令，未接触该物理硬件便无法导出内部种子。第三维是“所是因素”（something you are），指指纹、虹膜或三维面部几何等生理特征；由于生物特征终身不可吊销重设，现代规范强制生物特征仅在本地安全芯片内完成比对以解锁本地私钥，绝不将原始生物模板上传远端服务器。高价值系统普遍启用多因素认证（multi-factor authentication，简称 MFA，要求同时出示至少两个正交维度凭证的机制）。先输口令再答预设安全问题因两者同属“所知因素”而仍属单因素，唯有“所知加所持”或“所持加本地所是”的正交组合，才能在单一维度失守时维持防线完好。

在存量最广的文本口令体系中，服务端核验数据的存储方式决定了后端遭受结构化查询语言（Structured Query Language，简称 SQL）注入或备份遗失引发整表“拖库”后的生存底线。明文存口令会令一次只读泄露直接演变为全站沦陷与跨站自动化撞库。初步改进是改存安全散列算法 256（Secure Hash Algorithm 256，简称 SHA-256，输出 256 位定长摘要的单向密码学哈希函数，详见 9.1.4）计算的摘要 $H(P)$。然而无盐单轮快速哈希在离线算力对抗下极易失守。一方面，确定性哈希对相同口令恒输出相同摘要，攻击者事前对百亿常见口令预算好彩虹表（rainbow table，将哈希链压缩存储以便常数级查表反推明文的索引结构），脱库后数秒内即可批量还原全表所有常见弱口令。另一方面，SHA-256 专为高吞吐报文校验设计，全程仅含几十个 32 位字在核心寄存器内的位逻辑与模加运算，片外内存带宽需求精确为零，契合图形处理器（graphics processing unit，简称 GPU，集成上万个并行流处理器的吞吐型计算芯片）与专用集成电路（application-specific integrated circuit，简称 ASIC，定制硬化算术电路芯片）的并行形态，单张现代数据中心 GPU 每秒可执行 $2.0 \times 10^{10}$ 次单轮 SHA-256 试探。

为在数据库整表泄露的最坏威胁模型下守住离线防线，现代口令工程联合部署“每户独立高熵随机盐”与“内存困难慢哈希函数”，协同机理如下图所示。

![每户独立随机盐废除预计算彩虹表，Argon2id 动态工作矩阵利用片外显存带宽上限将单卡离线爆破吞吐压低逾三百万倍。](fig/argon2_roofline.svg){width=90%}

第一重防线在每次注册或改密时，由系统密码学随机数发生器为该账户单独生成不少于 128 位（16 字节）的公开随机串，称为盐（salt，打散哈希输入空间的每户独立随机前缀），与口令拼接后送入密钥派生函数（key derivation function，简称 KDF，将口令或主密钥派生为高强度核验值或子密钥的算法）计算 $V = \text{KDF}(\text{Salt}, P)$，并将明文盐与 $V$ 一并存库。面对 $2^{128}$ 种盐值空间，事前预算的无盐彩虹表全部作废，且相同口令在不同账户下核验值截然不同，迫使攻击者针对每个独立盐值从头遍历词典，令全库破解总算力随用户数线性倍增。

第二重防线刻意抬高单次求值的硬件访存成本。早期慢哈希（仅占百余字节寄存器的 PBKDF2 与仅占 4 KiB 片上暂存器的 bcrypt）虽靠数万轮迭代拉长耗时，仍难阻止 GPU 或现场可编程门阵列（field-programmable gate array，简称 FPGA）平铺数千条流水线。2015 年国际密码哈希竞赛优胜标准 Argon2（推荐混合模式 Argon2id）引入内存困难函数（memory-hard function，求值期间必须动态占用并高频伪随机读写大块内存的哈希构造）[^913-birrell-argon2-2016]，将瓶颈转移至 5.2.3 屋顶线模型揭示的片外内存带宽天花板。Argon2id 单次求值动态开辟数十兆字节（如 $M = 64\text{ MiB}$）的工作矩阵，执行 $t$ 轮数据依赖的跨块读写混合；削减内存改用重算会令算力开销指数膨胀，足额分配内存则使配备 80 GiB 高带宽显存（high bandwidth memory，简称 HBM，三维堆叠超宽接口显存）的旗舰 GPU 至多驻留约 1200 个并发工作区，且每次哈希必须在显存总线上搬运数百兆字节流量。

定量核算可直观对比两者的离线经济账。取无盐 SHA-256 峰值算力 $R_{\text{compute}} = 2.0 \times 10^{10}\text{ 次/秒}$、HBM 持续带宽 $B_{\text{HBM}} = 3200\text{ GiB/s}$ 的数据中心 GPU，面对 $K = 10^{10}$ 候选词条与 $U = 10^6$ 名脱库用户。无盐单轮 SHA-256 显存流量为零且单次计算可同时比对全库百万摘要，遍历百亿词典仅需 $K / R_{\text{compute}} = 0.5\text{ 秒}$。换用 128 位独立盐加 Argon2id（$M = 64\text{ MiB} = 0.0625\text{ GiB}$，扫描 $t = 4$ 轮，每轮一读一写系数为 $2$）后，单次哈希显存流量与带宽受限吞吐率分别为

$$D_{\text{hash}} = 2 \times t \times M = 2 \times 4 \times 0.0625\text{ GiB} = 0.5\text{ GiB}, \qquad R_{\text{Argon2id}} = \min\!\left(R_{\text{compute}},\, \frac{B_{\text{HBM}}}{D_{\text{hash}}}\right) = 6400\text{ 次/秒}$$

单卡猜测吞吐被压低 $3.125 \times 10^6$ 倍，而正常登录时服务端中央处理器（central processing unit，简称 CPU）算一次仅耗时数十毫秒。在此速率下破解单户需 $10^{10} / 6400 \approx 18.08\text{ 天}$，遍历百万独立盐账户累计需约 $49547$ 卡年。下方函数实现了该双约束屋顶线吞吐核算。

```python
def password_crack_roofline(
    compute_hashes_s: float, mem_bw_gib_s: float, mem_mib: float, passes: int, rw_factor: float = 2.0
) -> float:
    """核算单卡 GPU 在算力上限与显存带宽屋顶线双重约束下的口令离线猜测吞吐率（次每秒）。"""
    if mem_mib <= 0.0 or passes <= 0:
        return compute_hashes_s
    gib_per_hash = (rw_factor * passes * mem_mib) / 1024.0
    bw_bound_hashes_s = mem_bw_gib_s / gib_per_hash
    return min(compute_hashes_s, bw_bound_hashes_s)
```

加盐慢哈希解决了脱库离线爆破，却挡不住客户端侧的实时网络钓鱼（phishing）中继。当高仿钓鱼站 `https://l0gin-phish.example.net` 诱骗用户输入口令及 6 位 TOTP 动态码时，后台可在百毫秒内将该“脱离信道上下文的可转发共享秘密”实时中继至真实站 `https://login.example.org` 窃取会话。为此，线上快速身份验证第二版（Fast Identity Online 2，简称 FIDO2）与 Web 认证接口（Web Authentication，简称 WebAuthn，浏览器调用本地公钥认证器的标准接口）定义了通行密钥（passkey，绑定源域名的非对称公私钥无口令凭证）[^913-birrell-argon2-2016]，如下图所示。

![浏览器可信内核提取底层真实传输层安全源域名交由硬件芯片绑定签名，使经钓鱼中继站转发的断言在真实站点验签时确定性失败。](fig/webauthn_origin.svg){width=90%}

注册阶段，用户硬件安全芯片针对当前源域名生成公私钥对（见 9.1.4），仅将公钥交服务端存档，私钥永久封存在芯片内。登录阶段，服务端下发一次性随机挑战 `challenge`；网页脚本无权自填域名参数，必须调用浏览器内核 `navigator.credentials.get()`，由内核从底层传输层安全（Transport Layer Security，简称 TLS，加密并认证服务端身份的传输协议）连接提取真实源域名 `browser_tls_origin`，连同挑战一并送芯片签名。误入钓鱼中继站时，浏览器内核诚实上报钓鱼域名，签出的断言在中继回真实站按 `expected_rp_origin` 验签时必定失败。下方函数展示了源域名绑定签发与抗中继验签逻辑。

```python
def webauthn_sign_assertion(device_secret: bytes, browser_tls_origin: str, challenge: bytes) -> str:
    """模拟硬件安全密钥将浏览器实测 TLS 源域名与服务端随机挑战绑定签发认证断言。"""
    msg = browser_tls_origin.encode("utf-8") + b"|" + challenge
    return hmac.new(device_secret, msg, hashlib.sha256).hexdigest()


def webauthn_verify_assertion(
    registered_secret: bytes, expected_rp_origin: str, challenge: bytes, signature_hex: str
) -> bool:
    """服务端按自身真实源域名核验通行密钥断言，自动阻断经钓鱼域名中继的伪造响应。"""
    expected_sig = webauthn_sign_assertion(registered_secret, expected_rp_origin, challenge)
    return hmac.compare_digest(expected_sig, signature_hex)
```

[^913-birrell-argon2-2016]: Alex Biryukov、Daniel Dinu 与 Dmitry Khovratovich 于 2016 年在《IEEE European Symposium on Security and Privacy》发表《Argon2, New Generation of Memory-Hard Functions for Password Hashing and Other Applications》（RFC 9106）；通行密钥规范见万维网联盟与 FIDO 联盟《Web Authentication, An API for accessing Public Key Credentials》。

## 访问控制矩阵对偶与困惑代理人防御

主体通过身份认证后即进入访问控制裁决。1971 年，兰普森（Butler Lampson）提出访问控制矩阵（access control matrix）模型[^913-lampson-protection-1974]：二维矩阵 $M$ 的行对应发起操作的主体（subject，如用户进程或微服务身份），列对应受保护的被动客体（object，如文件、内存段或套接字），单元格 $M[S, O]$ 记录允许的操作集合。真实系统包含数万主体与数千万客体，矩阵 $M$ 极度稀疏；围绕按列还是按行压缩存储这张稀疏矩阵，系统设计分化出两条高度对偶的路线，如下图所示。

![访问控制矩阵按列形成访问控制列表并因环境权限诱发困惑代理人漏洞，按行形成能力凭证并以显式句柄传递消除越权。](fig/acl_cap_deputy.svg){width=90%}

按列切分将每列非空条目附着在客体资源旁，构成访问控制列表（access control list，简称 ACL），4.1.10 的 UNIX 文件九位权限掩码与扩展 POSIX ACL 均属此类。为避免人员转岗时在海量资源 ACL 上遗留陈旧条目，企业与云平台普遍引入基于角色的访问控制（role-based access control，简称 RBAC，将客体权限授予岗位角色再将用户划入角色的间接授权模型）。按列 ACL 的核心优势是面向资源的集中审计与即时撤权，查看 `/etc/shadow` 的 ACL 列即可清点全部获权主体，删去条目即可瞬间撤权。

然而纯粹依赖 ACL 的架构存在环境权限（ambient authority，进程无须在调用点显式出示凭证、仅凭自身全局身份便自动在每次系统调用中生效的隐式特权），极易诱发哈迪（Norm Hardy）于 1988 年剖析的困惑的代理人（confused deputy，高权限服务被低权限调用者参数诱骗而误用自身环境权限破坏第三方资源的漏洞）[^913-hardy-confuseddeputy-1988]。如上图左栏所示，高权限编译服务 `compiler_svc` 为向计费文件 `/etc/billing.log` 追加扣费记录而在该文件 ACL 上拥有写权限，低权限用户 `mallory` 则无权写该文件。当 `mallory` 请求编译并将输出路径参数填为 `"/etc/billing.log"` 时，`compiler_svc` 调用 `open("/etc/billing.log", O_WRONLY)` 写出产物，内核仅核对调用进程 `compiler_svc` 具有写权限便合法放行，导致核心账单被覆写损毁。Web 安全中的跨站请求伪造（cross-site request forgery，简称 CSRF，恶意网页诱使浏览器自动附带环境会话 Cookie 请求银行接口）与服务端请求伪造（server-side request forgery，简称 SSRF，外部请求诱使具内网环境权限的网关代读云元数据）均属困惑代理人的同构重现。

按行切分的对偶路线将每行非空权限铸造为不可伪造的“客体引用加权限掩码”令牌交由主体持有，称为能力凭证（capability）。能力凭证将“指认目标客体”与“证明操作授权”捆绑在同一句柄内，彻底废除全局路径环境权限。典型工程实例包括三类：UNIX 进程已打开的文件描述符（file descriptor，内核私有描述符表中绑定底层文件对象与读写模式的整数句柄）、4.1.14 微内核 seL4 与 Fuchsia 的内核端点对象凭证，以及微服务中经基于哈希的消息认证码（hash-based message authentication code，简称 HMAC，对称密钥防篡改校验码，见 9.1.4）签发的窄作用域 JSON Web 令牌（JSON Web Token，简称 JWT，携带结构化权限声明的自包含密码学令牌）或预签名对象存储链接。

如前图右栏所示，能力化编译服务 `cap_compile_service` 拒绝裸路径字符串，强制调用者显式传入源码只读句柄 `src_cap` 与产物可写句柄 `out_cap`，服务私有的记账句柄 `billing_cap` 专供扣费使用；`mallory` 拿不到也无法伪造 `/etc/billing.log` 的写句柄，越权漏洞从根源消解。作为对偶权衡，能力凭证可跨主体传递，集中清点与紧急吊销需借助内核撤销间接表或短租约机制实现。下方代码对比了 ACL 服务触发越权与 Capability 服务显式持证免疫的执行逻辑。

```python
def acl_compile_service(
    acl_table: dict[str, dict[str, set[str]]], fs: dict[str, str], caller: str, out_path: str
) -> bool:
    """基于环境权限 ACL 的编译服务因直接动用自身高权限写任意目标路径而触发困惑的代理人漏洞。"""
    if "r" not in acl_table.get("/home/" + caller + "/main.c", {}).get("compiler_svc", set()):
        return False
    if "w" not in acl_table.get(out_path, {}).get("compiler_svc", set()):
        return False
    fs[out_path] = "ELF_BINARY_FROM_" + caller
    fs["/etc/billing.log"] = fs.get("/etc/billing.log", "") + f"charge:{caller}\n"
    return True


def mint_capability(kernel_key: bytes, obj_path: str, perms: str) -> tuple[str, str, str]:
    """内核签发绑定目标客体与权限掩码的不可伪造能力凭证句柄。"""
    tag = hmac.new(kernel_key, f"{obj_path}|{perms}".encode("utf-8"), hashlib.sha256).hexdigest()[:16]
    return (obj_path, perms, tag)


Cap = tuple[str, str, str]


def cap_compile_service(
    kernel_key: bytes, fs: dict[str, str], src_cap: Cap, out_cap: Cap, billing_cap: Cap
) -> bool:
    """基于能力凭证的编译服务要求调用者显式传入输出句柄，从架构根源消除困惑的代理人。"""
    for path, perms, tag in (src_cap, out_cap, billing_cap):
        if mint_capability(kernel_key, path, perms)[2] != tag:
            return False
    if "r" not in src_cap[1] or "w" not in out_cap[1] or "w" not in billing_cap[1]:
        return False
    fs[out_cap[0]] = "ELF_BINARY_FROM_" + fs[src_cap[0]]
    fs[billing_cap[0]] = fs.get(billing_cap[0], "") + "charge:1\n"
    return True
```

[^913-lampson-protection-1974]: Butler W. Lampson 于 1971 年提出访问控制矩阵模型，并于 1974 年在《ACM SIGOPS Operating Systems Review》第 8 卷第 1 期发表《Protection》。

[^913-hardy-confuseddeputy-1988]: Norm Hardy 于 1988 年在《ACM SIGOPS Operating Systems Review》第 22 卷第 4 期发表《The Confused Deputy (or why capabilities might have been invented)》。

## 特权分离架构与多层级纵深沙箱边界

即便服务消除了环境权限，一旦解析复杂外部输入的模块自身触发内存破坏漏洞，攻击者仍会夺取该进程的指令流。传统单体守护进程或富媒体应用往往在同一虚拟地址空间内既用数万行 C/C++ 代码解析外部报文与脚本，又缓存服务器长期私钥，甚至全程以超级用户身份（用户标识符 UID 为 0）运行。这种单体架构将最脆弱的解析器与核心资产捆入同一庞大的可信计算基（trusted computing base，简称 TCB，一旦失效即危及全局安全策略的所有软硬件组件集合），令单处越界写即可演变为整机失陷。

收敛破坏半径的治本范式是特权分离（privilege separation）与沙箱化（sandboxing），其双域重构如下图所示。系统沿信任边界拆分为两类协作进程：驻留 TCB 内的特权监控核（Monitor 或 Broker）仅数千行扁平可审计代码，独占私钥、文件打开权与身份切换权；剥离出 TCB 外的无特权沙箱工作池承担全部不可信字节流解析，启动后立即卸除特权并锁入沙箱，仅经窄类型化进程间通信（inter-process communication，简称 IPC，跨进程交换受控消息的内核通道）管道向监控核提交枚举请求并接受完全仲裁。

![特权分离架构将复杂高危的外部字节流解析剥离至无特权沙箱工作池，仅经窄类型化进程间通信管道向极小特权监控核请求受控服务。](fig/privsep_arch.svg){width=90%}

OpenSSH `sshd` 与现代多进程浏览器是特权分离的两座里程碑[^913-provos-privsep-2003]。2003 年重构后的 `sshd` 由精简监控父进程在每次新连接到达时派生预认证子进程，子进程调用 `chroot("/var/empty")` 锁入空目录并调用 `setuid` 不可逆地降权为伪账户 `sshd`，在空沙箱内完成高危密钥交换与解压，需私钥签名时仅能经内部套接字请求父进程代办。多进程浏览器的站点级隔离（Site Isolation）同样由精简主控进程掌管磁盘网络，剥夺渲染工作进程一切直接系统资源访问权；针对 9.1.6 处理器推测执行侧信道可跨语言虚拟机读取同进程内存的威胁，站点级隔离强制按站点源分配独立操作系统进程与独立硬件页表，使失陷的广告渲染进程在物理页表层面根本映射不到网银页面数据。

围绕沙箱边界的性能与隔离强度权衡，现代系统自进程内向硬件虚拟化构建了四层纵深沙箱谱系，如下图所示。

![从进程内软件故障隔离位掩码寻址、系统调用过滤、容器命名空间到轻量微虚拟机，跨界开销递增而共享宿主机内核攻击面递减。](fig/sandbox_spectrum.svg){width=90%}

最内层是进程内软件故障隔离（software fault isolation，简称 SFI，借编译期控制流验证与机器码访存插桩在同进程地址空间内隔离不可信模块的技术），由瓦赫贝（Robert Wahbe）等人于 1993 年提出，并在可移植字节码 Web 汇编（WebAssembly，简称 Wasm）中成为边缘网关与数据库插件基石[^913-wahbe-sfi-1993]。Wasm 将返回地址存于不可寻址的宿主保护栈并校验间接调用函数签名，根除返回导向编程（return-oriented programming，简称 ROP，拼接既有指令片段劫持控制流的攻击，见 9.1.2）；数据访存仅限容量为 $2$ 的幂次字节的连续线性内存，编译器自动对客户偏移量插入零分支按位与掩码 `safe_off = guest_addr & mask`（或配合 4 GiB 硬件保护页），将任意越界偏移在数学上严格折叠回自有内存区间。

推进至操作系统内核入口，失陷进程若想读写外部文件或拉起外壳程序，必先执行 `syscall` 陷入内核。Linux 安全计算伯克利包过滤器（secure computing with Berkeley Packet Filter，简称 `seccomp-bpf`，在系统调用入口执行不可卸载过滤字节码的内核机制）允许工作进程仅放行 `read`、`write`、`futex` 与 `exit_group`，一旦捕获 `execve` 或 `openat` 立即终结进程；FreeBSD 的 Capsicum 则在调用 `cap_enter()` 后永久切断一切全局命名空间通道，仅许操作预传入的文件描述符凭证。

扩展至多租户云平台，4.1.13 的容器利用命名空间（namespaces）隔离资源视图并用控制组（control groups，简称 `cgroups`）限制配额，但所有容器仍共享宿主机包含三百余个系统调用的宏内核。为收缩宏内核提权攻击面，无服务器平台一方面采用 Google gVisor 等用户态应用内核拦截模拟容器系统调用，另一方面采用 AWS Firecracker 等轻量微虚拟机（micro virtual machine，简称 MicroVM，基于硬件虚拟化扩展剔除冗余外设的极简虚拟机），在百毫秒内启动拥有独立精简客体内核的硬件隔离域。

定量账本解释了为何生产系统需要多层沙箱协同。设云边缘网关每秒调用 $N_{\text{call}} = 10^6$ 次租户过滤插件：若每次跨越独立 `seccomp-bpf` 进程，套接字往返伴随内核陷入、调度及转译后备缓冲器（translation lookaside buffer，简称 TLB，虚拟地址映射高速缓存，见 4.1.8）切换，单次延迟约 $t_{\text{ipc}} = 2.5\ \mu\text{s}$，百万次调用仅跨界切换便消耗 $2.5$ 核心秒（单核算力的 250%）；而同进程调用预编译 Wasm SFI 插件仅需寄存器保存与位掩码指令，单次约 $t_{\text{sfi}} = 4\text{ ns}$，百万次累计仅 4 ms（占单核 0.4%，快 625 倍）。工业界因而常以微虚拟机按租户划定外层硬物理页表边界，再在租户内部用 Wasm SFI 承载高频函数。下方函数展示了 SFI 零分支位掩码存储与 `seccomp-bpf` 白名单裁决逻辑。

```python
def sfi_masked_store_u32(linear_mem: bytearray, guest_addr: int, value_u32: int) -> int:
    """通过位掩码将不可信插件访存偏移强制折叠进 2 的幂次线性沙箱内存，实现零分支越界隔离。"""
    size = len(linear_mem)
    if size < 4 or (size & (size - 1)) != 0:
        raise ValueError("linear_mem size must be a power of two >= 4")
    safe_off = guest_addr & (size - 4)
    linear_mem[safe_off : safe_off + 4] = (value_u32 & 0xFFFFFFFF).to_bytes(4, "little")
    return safe_off


def seccomp_filter_syscall(allowlist: set[str], syscall_name: str) -> str:
    """模拟内核 seccomp-bpf 系统调用白名单过滤器对受限沙箱工作进程的实时裁决。"""
    return "ALLOW" if syscall_name in allowlist else "KILL_PROCESS"
```

[^913-provos-privsep-2003]: Niels Provos、Markus Friedl 与 Peter Honeyman 于 2003 年在第 12 届 USENIX Security Symposium 发表《Preventing Privilege Escalation》；浏览器站点级隔离见 Charles Reis 等人于 2019 年在第 28 届 USENIX Security Symposium 发表的《Site Isolation, Process Separation for Web Sites within the Browser》。

[^913-wahbe-sfi-1993]: Robert Wahbe 等人于 1993 年在第 14 届 ACM SOSP 发表《Efficient Software-Based Fault Isolation》；WebAssembly 体系见 Andreas Haas 等人于 2017 年在 ACM PLDI 发表的《Bringing the Web up to Speed with WebAssembly》。

## 强制访问控制与对偶多级安全格

传统文件权限与常规 ACL 统称自主访问控制（discretionary access control，简称 DAC，允许资源属主自主变更客体访问权限的模型）。一旦威胁模型纳入用户不慎运行的特洛伊木马（Trojan horse，表面执行正常功能却在后台暗中滥用调用者权限的程序，见 9.1.1），DAC“用户身份与程序意图混同”的软肋便暴露无遗：用户 `alice` 双击运行的第三方阅读器自动继承 `alice` 的 UID，内部木马无需触发任何漏洞，即可合法读取机密文件 `plan.doc`，在公共目录新建 `/tmp/cache.dat` 并执行 `chmod 666` 写入机密明文，交由同机低权限账户 `mallory` 取走。

封堵木马降级泄密与失陷服务横向破坏必须引入强制访问控制（mandatory access control，简称 MAC，由全局策略统一为主客体绑定安全标签并强制裁决、连属主本人亦无权放宽的体系）。Linux 主线内核集成的安全增强型 Linux（Security-Enhanced Linux，简称 SELinux）及 Android 应用沙箱围栏是 MAC 的工业标准实现[^913-bell-lapadula-1973]。SELinux 采用类型强制（type enforcement，简称 TE，按进程域标签与资源类型标签白名单逐项授权的机制）：例如 Web 进程标为 `httpd_t` 域，网页文件标为 `httpd_sys_content_t`，口令库标为 `shadow_t`；即便 UID 为 0 的 Web 进程被攻破，受困于 `httpd_t` 域的攻击指令在企图读取 `shadow_t` 文件时仍会被内核当场拦截。

针对需要按机密等级或可信等级严格分层管控的系统，安全理论建立了两座数学对偶的多级安全（multi-level security，简称 MLS，基于偏序安全格约束跨级流向的模型）格体系，如下图所示。

![贝尔-拉帕杜拉保密格强制信息自低密流向高密以阻断降级泄密，对偶的比巴完整性格强制数据自高完整流向低完整以防脏输入污染。](fig/mac_dual_lattice.svg){width=90%}

左半部的贝尔-拉帕杜拉模型（Bell-LaPadula model，简称 BLP）于 1973 年提出[^913-bell-lapadula-1973]，专司守护机密性。设密级由低到高为公开（0）、内部（1）、机密（2）与绝密（3），主体许可级为 $L(S)$，客体密级为 $L(O)$。BLP 以两条公理锁定信息单向自下而上流动：简单安全特性规定“不上读”（no read up），仅当 $L(S) \ge L(O)$ 时允许读，防止低密主体越级偷看；星号特性规定“不下写”（no write down），仅当 $L(S) \le L(O)$ 时允许写，硬性禁止接触过机密报表的阅读器木马向公开级 `/tmp/cache.dat` 写入任何比特，一举截断降级外泄通道。

因 BLP 不检验数据可信度（允许低密不可信源盲写高密文件），比巴（Kenneth Biba）于 1977 年提出右半部对偶的比巴完整性模型（Biba integrity model）[^913-bell-lapadula-1973]，专司守护完整性。设完整级 $I$ 由低到高为不可信外部输入（0）、普通应用（1）与系统核心（2），Biba 翻转不等号将流向锁定为自高可信源流向低可信端：“不下读”（no read down）要求 $I(S) \le I(O)$ 方可读，禁止高完整系统守护进程吞入低完整临时目录的脏配置；“不上写”（no write up）要求 $I(S) \ge I(O)$ 方可写，Windows 强制完整性控制即借此规则将低完整级的浏览器渲染沙箱隔离在用户常规文档与系统启动项之外。下方函数实现了联合裁决 BLP 与 Biba 双格的强制检查器。

```python
def mac_dual_check(subj_sec: int, subj_int: int, obj_sec: int, obj_int: int, op: str) -> bool:
    """联合执行 Bell-LaPadula 保密格（不上读不下写）与 Biba 完整性格（不下读不上写）强制访问裁决。"""
    if op == "read":
        return subj_sec >= obj_sec and subj_int <= obj_int
    if op == "write":
        return subj_sec <= obj_sec and subj_int >= obj_int
    return False
```

[^913-bell-lapadula-1973]: David E. Bell 与 Leonard J. LaPadula 于 1973 年发布 MITRE 报告《Secure Computer Systems, Mathematical Foundations》（ESD-TR-73-278）；Kenneth J. Biba 于 1977 年发布《Integrity Considerations for Secure Computer Systems》（ESD-TR-76-372）；SELinux 实现见 Peter Loscocco 与 Stephen Smalley 在 2001 年 USENIX ATC 发表的论文。

## 语言级信息流控制与无干扰性边界

操作系统级 MAC 的粒度停留在整个进程或文件。对于在同一进程内存中并发处理海量用户私密字段并返回公开统计页面的后端服务，进程级标签极易引发“标签膨胀”，即一旦读过一次高密字段，整个进程便被永久染成高密级而无法再对外返回普通响应。为将管控细化至单个变量与表达式粒度，编程语言研究建立了信息流控制（information flow control，简称 IFC，在程序变量与控制流上追踪安全标签传播以阻断违规数据流的机制）[^913-sabelfeld-ifc-2003]，涵盖运行期维护字节影子污点位的动态污点追踪（dynamic taint analysis）与编译期零运行开销证明的静态安全类型系统。

语言级 IFC 的核心挑战在于秘密数据存在两条外泄通道，如下图所示。第一种是显式信息流（explicit flow，直接赋值或算术派生的数据依赖流），如 `pub_out = secret_key`，右值高密级大于左值公开级（$1 > 0$）时立即可被拦截。第二种极易被纯数据污点引擎漏放的是隐式信息流（implicit flow，以高密变量作分支或循环谓词、借特定语句是否执行来编码秘密的控制依赖流）：例如先置 `pub_out = 0` 再执行 `if (secret_bit == 1) { pub_out = 1; }`，分支内赋值右端仅为干净常量 $1$，分支结束后 `pub_out` 却已完整复刻了机密比特。

![语言级静态类型系统追踪变量标签与条件分支程序计数器标签，同时拦截显式赋值流与控制依赖隐式流以证明无干扰性。](fig/ifc_noninterference.svg){width=90%}

静态安全类型系统为此引入程序计数器安全标签（program-counter label，记为 `pc_label`，记录当前语句所受全部外围条件谓词的最高密级上界）。顺序块初值 `pc_label` 为公开级 $0$；踏入含高密谓词的分支体时，作用域内的 `pc_label` 升为高密级 $1$。编译器对每条赋值强制校验 $\max(\text{pc\_label},\, \text{label}(\text{rhs})) \le \text{label}(\text{dst})$，在高密分支内向公开变量赋常量因 $\max(1, 0) > 0$ 而被静态阻断。

通过该静态类型检验的终止程序满足戈根（Joseph Goguen）与梅塞格尔（José Meseguer）于 1982 年形式化定义的无干扰性（non-interference，高密级输入的任意变更绝不改变低密级观察者可见输出的安全性质）[^913-sabelfeld-ifc-2003]：记低密可观察正常输出为 $\text{Out}_L(H, L)$，对任意固定低密输入 $L$ 与任意两组高密秘密输入 $H_1, H_2$ 恒有

$$\text{Out}_L(H_1, L) = \text{Out}_L(H_2, L)$$

从而在数学上保证低密观察者无法从正常输出推知关于高密秘密 $H$ 的任何信息。下方函数实现了依托 `pc_label` 同时阻断显式流与分支隐式流的静态检查器。

```python
def ifc_check_program(stmts: list[tuple], var_labels: dict[str, int], pc_label: int = 0) -> bool:
    """静态安全类型信息流检查器，同时拦截高密级向低密级的显式赋值流与条件分支隐式信息流。"""
    for item in stmts:
        kind = item[0]
        if kind == "assign":
            _, dst, src_vars = item
            rhs_label = max([pc_label] + [var_labels[v] for v in src_vars])
            if rhs_label > var_labels[dst]:
                return False
        elif kind == "if":
            _, cond_vars, body = item
            branch_pc = max([pc_label] + [var_labels[v] for v in cond_vars])
            if not ifc_check_program(body, var_labels, branch_pc):
                return False
    return True
```

[^913-sabelfeld-ifc-2003]: Joseph A. Goguen 与 José Meseguer 于 1982 年在《IEEE Symposium on Security and Privacy》发表《Security Policies and Security Models》提出无干扰性；语言级信息流综述见 Andrei Sabelfeld 与 Andrew C. Myers 于 2003 年在《IEEE JSAC》第 21 卷第 1 期发表的《Language-Based Information-Flow Security》。

需要明确的是，纯软件访问控制与语言级无干扰性仅覆盖程序抽象语义定义的正常输出流，并未涵盖借共享底层软硬件物理资源折射秘密状态的隐蔽信道（covert channel，经非通信共享资源违规传信的通道；受害程序无意泄露物理状态时称侧信道 side channel），如高密分支执行不同耗时循环或替换共享末级缓存（last-level cache，简称 LLC）特定缓存行引发的纳秒级时序差异。支撑通行密钥与能力令牌不可伪造性的密码学原语将在 9.1.4 严格展开，跨越硬件微结构的计时、缓存与推测执行侧信道防护将在 9.1.6 深入剖析；而在大语言模型智能体混置系统指令与外部不可信检索文本的新场景中，本节确立的能力凭证显式缩权、进程外参考监视器仲裁与多层沙箱隔离同样构成了 8.3.6 与 9.1.10 守护智能体工具调用安全的工程基石。

## 参考来源

| 作者或机构 | 文献、规范或课程来源 | 核心贡献与本节对应机制 |
| --- | --- | --- |
| Alex Biryukov, Daniel Dinu, Dmitry Khovratovich | Argon2, New Generation of Memory-Hard Functions for Password Hashing and Other Applications，《IEEE EuroS&P》（2016 年，RFC 9106） | 内存困难口令哈希构造与依托片外显存带宽屋顶线压制并行硬件离线爆破的定量机理 |
| W3C, FIDO Alliance | 《Web Authentication, An API for accessing Public Key Credentials》（WebAuthn Level 2/3 标准规范） | 浏览器可信内核提取底层 TLS 真实源域名交由硬件安全密钥绑定签名以防御实时中继钓鱼 |
| Butler W. Lampson, Norm Hardy | Protection，《ACM SIGOPS Operating Systems Review》8(1)，1974 年；The Confused Deputy，《ACM SIGOPS OSR》22(4)，1988 年 | 访问控制矩阵抽象模型、按列 ACL 与按行 Capability 对偶性及环境权限诱发困惑代理人分析 |
| Niels Provos, Markus Friedl, Peter Honeyman; Charles Reis 等 | Preventing Privilege Escalation，《USENIX Security》（2003 年）；Site Isolation，《USENIX Security》（2019 年） | OpenSSH 守护进程与现代多进程浏览器站点级隔离的特权分离架构及最小可信计算基实践 |
| Robert Wahbe 等; Andreas Haas 等 | Efficient Software-Based Fault Isolation，《ACM SOSP》（1993 年）；Bringing the Web up to Speed with WebAssembly，《ACM PLDI》（2017 年） | 进程内软件故障隔离编译期结构化控制流与线性内存位掩码寻址的低延迟沙箱机制 |
| David E. Bell, Leonard J. LaPadula; Kenneth J. Biba | 《Secure Computer Systems》（MITRE ESD-TR-73-278，1973 年）；《Integrity Considerations for Secure Computer Systems》（ESD-TR-76-372，1977 年） | 守护机密性的“不上读、不下写”保密格与守护完整性的“不下读、不上写”对偶多级安全格 |
| Joseph A. Goguen, José Meseguer; Andrei Sabelfeld, Andrew C. Myers | Security Policies and Security Models，《IEEE S&P》（1982 年）；Language-Based Information-Flow Security，《IEEE JSAC》21(1)，2003 年 | 无干扰性形式化安全准则、动态污点与静态安全类型系统及程序计数器标签拦截分支隐式流 |
| MIT 6.858 / 6.5660, UC Berkeley CS 161 | 麻省理工学院《Computer Systems Security》与加州大学伯克利分校《Computer Security》公开课程讲义 | 用户认证工程、Linux `seccomp-bpf` 系统调用过滤、SELinux 类型强制与多层级沙箱教学体系 |
