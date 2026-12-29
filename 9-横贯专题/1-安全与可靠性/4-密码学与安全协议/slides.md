# 密码学与安全协议

## 跨越不可信公网的信任收缩与密码脉络

<!-- 大纲 密码学原语 -->

![](fig/roadmap.svg){width=74%}

操作系统权限检查无法跨越开放公网路由。本节依托计算困难性将对整条物理信道的信任收缩为对短密钥的信任，依次拆解四大密码原语及安全传输协议组装法则。

## 四大原语职责边界与 AEAD 随机数铁律

![](fig/aead_nonce.svg){width=71%}

对称认证加密、哈希、公钥协商与数字签名各司其职；单纯流加密易遭按位翻转篡改，AEAD 同时保护密文与关联包头完整性，但同一密钥下绝对禁止重复使用随机数。

## 先加密后认证的 AEAD 封装与常数时间验签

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

接收端在触碰解密逻辑前先用常数时间比对核验覆盖关联包头与密文的标签，从根源阻断按位翻转篡改、填充预言与计时侧信道攻击。

## 密码学哈希的生日悖论碰撞上界核算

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

由 $P_{\text{coll}} \approx 1 - \exp(-q(q-1)/(2 \cdot 2^n))$ 可知，$n$ 比特摘要仅需 $q_{0.5} \approx 1.177 \times 2^{n/2}$ 次求值即大概率碰撞，故现代系统至少采用 256 比特哈希。

## 经典数论公钥与后量子格密码通信开销对比

| 原语代表标准 | 底层困难问题或结构 | 公钥尺寸 | 密文或签名尺寸 | 量子安全评估与部署定位 |
|---|---|---|---|---|
| `AES-256-GCM` | 对称分组伪随机置换 | 无公钥（32 B 密钥） | 16 B 认证标签 | 抗 Grover 平方根搜索，数据流主力 |
| `X25519` | 椭圆曲线离散对数 | 32 B | 32 B 临时公钥 | 紧凑高效，受 Shor 量子算法威胁 |
| `Ed25519` | 爱德华曲线离散对数 | 32 B | 64 B 数字签名 | 确定性随机数，受 Shor 算法威胁 |
| `RSA-3072` | 大合数质因数分解 | 384 B | 384 B 密文或签名 | 运算较慢，受 Shor 算法威胁 |
| `ML-KEM-768` | 模格带误差学习 | 1184 B | 1088 B 封装密文 | 抗量子密钥封装，适合混合握手 |
| `ML-DSA-65` | 模格带误差学习 | 1952 B | 3309 B 数字签名 | 抗量子签名，证书链需传输层压缩 |

真实系统均采用公钥协商或封装短对称会话密钥再以 AEAD 加密数据流的混合加密范式；`X25519MLKEM768` 混合密钥交换可在单轮往返内阻断先收割后解密威胁。

## 中间人劫持、PKI 信任链与证书透明度审计

<!-- 大纲 密钥分发与安全协议 -->

![](fig/mitm_pki_ct.svg){width=72%}

纯密钥交换无法抵御主动中间人替换公钥；PKI 借分级签名证书绑定域名与公钥，并依托自动化短期证书与证书透明度（CT）公开默克尔树日志化解根 CA 木桶风险。

## TLS 1.3 前向保密握手与 0-RTT 重放边界

![](fig/tls13_handshake.svg){width=72%}

TLS 1.3 首包直发临时公钥在 `1-RTT` 内建立加密会话，握手结束即销毁临时私钥以保障历史流量前向保密；`0-RTT` 早数据缺乏服务端新鲜挑战，严禁承载非幂等写操作。

## 绑定完整握手转录哈希的 1-RTT 密钥协商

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

服务端长期私钥仅对覆盖首包起全部报文的转录哈希做数字签名，任何在途密码套件降级篡改均会导致两端转录摘要失配并在发送业务数据前中止握手。

## 抵御重放攻击的滑动位图窗口校验器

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

安全协议分别依靠递增序列号加滑动位图窗口、密码学随机挑战响应以及带容限同步时间戳三类新鲜性机制，在容忍网络自然乱序的同时精确拦截旧报文重放。
