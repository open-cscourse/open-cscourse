"""9.1.4 密码学与安全协议教学示意代码（仅使用 Python 标准库）。"""
import hashlib
import hmac
import math
import secrets

# 256 位安全素数 p = 2q + 1 与阶为素数 q 的子群生成元 g = 4
DH_Q: int = (1 << 255) + 115095
DH_P: int = 2 * DH_Q + 1
DH_G: int = 4


def _int33(val: int) -> bytes:
    return val.to_bytes(33, "big")


def xor_bytes(lhs: bytes, rhs: bytes) -> bytes:
    """对两段等长字节串执行按位异或。"""
    if len(lhs) != len(rhs):
        raise ValueError("xor_bytes length mismatch")
    return bytes(a ^ b for a, b in zip(lhs, rhs))


def _ctr_keystream(enc_key: bytes, nonce: bytes, length: int) -> bytes:
    out = bytearray()
    counter = 0
    while len(out) < length:
        blk = hashlib.sha256(enc_key + nonce + counter.to_bytes(4, "big")).digest()
        out.extend(blk)
        counter += 1
    return bytes(out[:length])


def _aead_subkeys(master_key: bytes) -> tuple[bytes, bytes]:
    enc_k = hmac.new(master_key, b"enc-subkey", hashlib.sha256).digest()
    mac_k = hmac.new(master_key, b"mac-subkey", hashlib.sha256).digest()
    return enc_k, mac_k


def _aead_tag(mac_k: bytes, nonce: bytes, aad: bytes, ciphertext: bytes) -> bytes:
    framed = len(aad).to_bytes(8, "big") + aad + len(nonce).to_bytes(4, "big") + nonce + ciphertext
    return hmac.new(mac_k, framed, hashlib.sha256).digest()


def unauthenticated_ctr_crypt(enc_key: bytes, nonce: bytes, data: bytes) -> bytes:
    """无完整性认证的单纯计数器流式加解密，用于演示按位翻转延展篡改与随机数复用泄密。"""
    return xor_bytes(data, _ctr_keystream(enc_key, nonce, len(data)))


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


def schnorr_keygen(seed_int: int | None = None) -> tuple[int, int]:
    """在素数阶子群上生成非对称签名私钥与公钥对。"""
    sk = seed_int if seed_int is not None else (secrets.randbelow(DH_Q - 2) + 1)
    pk = pow(DH_G, sk, DH_P)
    return sk, pk


def schnorr_sign(sk: int, message: bytes) -> tuple[int, int]:
    """用长期私钥生成离散对数数字签名。"""
    pk = pow(DH_G, sk, DH_P)
    k = secrets.randbelow(DH_Q - 2) + 1
    r = pow(DH_G, k, DH_P)
    e = int.from_bytes(hashlib.sha256(_int33(r) + _int33(pk) + message).digest(), "big") % DH_Q
    s = (k + e * sk) % DH_Q
    return r, s


def schnorr_verify(pk: int, message: bytes, sig: tuple[int, int]) -> bool:
    """用公开公钥核验数字签名的真实性与消息完整性。"""
    r, s = sig
    if not (1 <= r < DH_P and 0 <= s < DH_Q):
        return False
    e = int.from_bytes(hashlib.sha256(_int33(r) + _int33(pk) + message).digest(), "big") % DH_Q
    lhs = pow(DH_G, s, DH_P)
    rhs = (r * pow(pk, e, DH_P)) % DH_P
    return lhs == rhs


def hkdf_expand_label(shared_secret: bytes, transcript: bytes, label: bytes) -> bytes:
    """遵循 HKDF 先提取后扩展两步范式派生方向隔离的会话对称密钥。"""
    prk = hmac.new(b"tls13-salt", shared_secret, hashlib.sha256).digest()
    return hmac.new(prk, label + b"|" + transcript + b"\x01", hashlib.sha256).digest()


def _transcript_hash(
    c_rand: bytes, offer: bytes, c_pub: int, s_rand: bytes, s_pub: int, cert_pk: int
) -> bytes:
    payload = c_rand + offer + _int33(c_pub) + s_rand + _int33(s_pub) + _int33(cert_pk)
    return hashlib.sha256(payload).digest()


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
