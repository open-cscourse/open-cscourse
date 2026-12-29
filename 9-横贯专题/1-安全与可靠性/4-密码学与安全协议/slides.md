# 密码学与安全协议

## 流式密文篡改隐患与关联数据认证加密
<!-- 大纲 密码学原语与随机数铁律 -->

![](fig/aead_bitflip_guard.svg){width=54%}

无完整性保护的流式加密允许主动对手按位翻转密文定点篡改明文语义；关联数据认证加密（AEAD）同时绑定明文包头与密文并在解密前按常数时间核验标签。

## 随机数复用密钥流抵消事故与先加密后认证

![](fig/nonce_reuse_cancel.svg){width=54%}

同一对称密钥下重复使用随机数会使伪随机密钥流在两段密文异或中彻底抵消，并在伽罗瓦计数器模式（GCM）中直接暴露有限域认证子密钥导致任意报文伪造。

## 先加密后认证封装与常数时间验签实现

::: {.并排 left=58%}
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

接收端在触碰解密逻辑前先用 `hmac.compare_digest` 常数时间核验认证标签，从根源阻断按位篡改、填充预言与计时侧信道攻击。
:::

## 密码学哈希生日碰撞界与混合加密架构
<!-- 大纲 哈希碰撞界与后量子混合体系 -->

![](fig/hybrid_kem_dem.svg){width=54%}

公钥密钥封装机制（KEM）跨不可信公网安全协商短对称会话密钥，再交由硬件加速的对称认证加密高速封装大体积业务数据流，兼顾陌生建链与高吞吐。

## 生日悖论精确碰撞概率与近似上界核算

::: {.并排 left=58%}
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

由 $P_{\text{coll}} \approx 1 - \exp(-q(q-1)/(2 \cdot 2^n))$ 可知，$n$ 比特摘要仅需 $q_{0.5} \approx 1.177 \times 2^{n/2}$ 次随机求值即过半概率发生碰撞，因此抗碰撞摘要至少需 256 比特输出。
:::

## 量子计算不对称冲击与后量子混合密钥协商

![](fig/pqc_hybrid_budget.svg){width=54%}

Shor 量子算法可在多项式时间内攻破大数分解与椭圆曲线离散对数，现代协议拼接经典 X25519 与后量子模格 ML-KEM-768 共享秘密以抵御先收割后解密威胁。

## 纯密钥交换的中间人双向劫持机理
<!-- 大纲 公钥基础设施与安全传输协议 -->

![](fig/dh_mitm_hijack.svg){width=54%}

无身份认证的纯迪菲-赫尔曼交换无法抵御主动中间人双向替换公开模幂，攻击者同客户端与真实服务端分别建立两把独立会话密钥即可透明拆包窃听。

## 分级证书信任链与证书透明度公开审计

![](fig/pki_ct_audit.svg){width=54%}

公钥基础设施（PKI）由离线根机构经中间机构签发短期网站叶证书绑定域名与公钥，证书透明度（CT）依托公开只追加默克尔树日志及时暴露违规签发。

## 传输层安全单次往返握手与前向保密边界

![](fig/tls13_1rtt_flow.svg){width=54%}

TLS 1.3 首包直发临时公钥在单次往返（1-RTT）内完成密钥派生，会话结束即销毁临时私钥实现前向保密；零往返（0-RTT）早数据缺乏服务端新鲜挑战，严禁承载非幂等写操作。

## 绑定完整握手转录哈希的密钥协商实现

::: {.并排 left=58%}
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

服务端长期认证私钥对覆盖首包起全部报文的转录哈希签名，任何在途密码套件降级篡改均会导致转录摘要失配并在发送业务数据前中止握手。
:::

## 滑动位图抗重放窗口的乱序容忍与去重

::: {.并排 left=58%}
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

依托最高已收序号与 64 位整数滑动位图，接收端可在常数时间内放行窗口内的合法网络乱序包，同时精确拒止重复投递与滑出左界的过期旧报文。
:::
