"""9.1.6 侧信道与可信硬件教学示意代码（仅使用 Python 标准库）。"""
import hashlib
import hmac

HIT_NS = 4
MISS_NS = 84


class SetAssociativeCache:
    """模拟 W 路组相联缓存的命中缺失延迟、LRU 替换与 clflush 刷出指令。"""

    def __init__(self, num_sets: int = 64, ways: int = 4, line_size: int = 64) -> None:
        self.num_sets = num_sets
        self.ways = ways
        self.line_size = line_size
        self.sets: list[list[int]] = [[] for _ in range(num_sets)]

    def _split(self, addr: int) -> tuple[int, int]:
        line_addr = addr // self.line_size
        return line_addr % self.num_sets, line_addr

    def access(self, addr: int) -> int:
        set_idx, tag = self._split(addr)
        way_list = self.sets[set_idx]
        if tag in way_list:
            way_list.remove(tag)
            way_list.append(tag)
            return HIT_NS
        if len(way_list) >= self.ways:
            way_list.pop(0)
        way_list.append(tag)
        return MISS_NS

    def clflush(self, addr: int) -> None:
        set_idx, tag = self._split(addr)
        if tag in self.sets[set_idx]:
            self.sets[set_idx].remove(tag)


def prime_probe_detect_set(
    cache: SetAssociativeCache, eviction_set: list[int], victim_addr: int
) -> tuple[int, bool]:
    """执行预填充与探测流程，返回探测阶段总耗时以及受害者是否触碰了目标缓存组。"""
    for addr in eviction_set:
        cache.access(addr)
    cache.access(victim_addr)
    probe_ns = sum(cache.access(addr) for addr in reversed(eviction_set))
    evicted = probe_ns > len(eviction_set) * HIT_NS
    return probe_ns, evicted


def victim_bounds_bypass(
    cache: SetAssociativeCache, mem: bytes, idx: int, array_len: int,
    probe_base: int, mask_index: bool = False,
) -> int | None:
    """模拟分支预测错误下的瞬态越界访存，架构返回值回滚但缓存行状态保留。"""
    if idx < array_len:
        return mem[idx]
    spec_idx = (idx & (array_len - 1)) if mask_index else idx
    secret_byte = mem[spec_idx]
    cache.access(probe_base + secret_byte * 64)
    return None


def flush_reload_recover(
    cache: SetAssociativeCache, mem: bytes, leak_idx: int,
    array_len: int, probe_base: int, mask_index: bool = False,
) -> int | None:
    """通过 clflush 清空 256 项探测数组并重测访存耗时，从瞬态缓存足迹还原秘密字节。"""
    for b in range(256):
        cache.clflush(probe_base + b * 64)
    victim_bounds_bypass(cache, mem, leak_idx, array_len, probe_base, mask_index)
    hits = [b for b in range(256) if cache.access(probe_base + b * 64) < 20]
    return hits[0] if len(hits) == 1 else None


def ct_select_u32(cond_bit: int, a: int, b: int) -> int:
    """在不引入分支跳转的前提下，利用全 1 或全 0 位掩码恒定步数选择 32 位整数。"""
    mask = -(cond_bit & 1) & 0xFFFFFFFF
    return ((a & mask) | (b & (~mask & 0xFFFFFFFF))) & 0xFFFFFFFF


def ct_bytes_eq(x: bytes, y: bytes) -> bool:
    """按恒定指令步数异或累积全部字节差异，消除逐字节短路比对的前缀耗时侧信道。"""
    if len(x) != len(y):
        return False
    diff = 0
    for bx, by in zip(x, y):
        diff |= bx ^ by
    return diff == 0


def modexp_step_count(base: int, exp: int, mod: int, bits: int = 16, constant_time: bool = False) -> tuple[int, int]:
    """对比依赖私钥比特分支的平方乘与恒定步数位掩码模幂的乘法执行次数。"""
    acc = 1 % mod
    mul_steps = 0
    for i in range(bits - 1, -1, -1):
        acc = (acc * acc) % mod
        mul_steps += 1
        bit = (exp >> i) & 1
        if constant_time:
            cand = (acc * base) % mod
            mul_steps += 1
            acc = ct_select_u32(bit, cand, acc)
        elif bit == 1:
            acc = (acc * base) % mod
            mul_steps += 1
    return acc, mul_steps


def tpm_pcr_extend_chain(stages: list[bytes]) -> bytes:
    """从全零初始态出发，按顺序执行不可逆单向扩展 PCR_new = H(PCR_old || H(stage))。"""
    pcr = b"\x00" * 32
    for code in stages:
        stage_hash = hashlib.sha256(code).digest()
        pcr = hashlib.sha256(pcr + stage_hash).digest()
    return pcr


def verify_attestation_quote(
    hw_attest_key: bytes, quote_pcr: bytes, quote_nonce: bytes, quote_sig: bytes,
    expected_pcr: bytes, expected_nonce: bytes,
) -> bool:
    """远端验证者核验挑战随机数新鲜性、硬件证明签名以及启动链与飞地度量哈希。"""
    payload = quote_pcr + quote_nonce
    expected_sig = hmac.new(hw_attest_key, payload, hashlib.sha256).digest()
    sig_ok = hmac.compare_digest(quote_sig, expected_sig)
    return sig_ok and ct_bytes_eq(quote_pcr, expected_pcr) and ct_bytes_eq(quote_nonce, expected_nonce)


def create_attestation_quote(hw_attest_key: bytes, pcr: bytes, nonce: bytes) -> bytes:
    """由芯片受保护证明密钥对当前平台配置度量值与远端挑战随机数生成签名凭据。"""
    return hmac.new(hw_attest_key, pcr + nonce, hashlib.sha256).digest()


def puf_fuzzy_enroll(enroll_bits: list[int], secret_bytes: bytes, rep: int = 7) -> list[int]:
    """注册阶段将随机种子编码为重复纠错码字并与初始 SRAM 上电指纹异或生成公开辅助数据。"""
    secret_bits = [(byte >> b) & 1 for byte in secret_bytes for b in range(8)]
    codeword = [bit for bit in secret_bits for _ in range(rep)]
    if len(codeword) != len(enroll_bits):
        raise ValueError("enroll_bits length mismatch")
    return [cb ^ eb for cb, eb in zip(codeword, enroll_bits)]


def puf_fuzzy_reconstruct(noisy_bits: list[int], helper_bits: list[int], rep: int = 7) -> bytes:
    """结合公开纠错辅助数据消除 SRAM PUF 上电热噪声漂移，无持久化存盘还原芯片根密钥。"""
    codeword = [nb ^ hb for nb, hb in zip(noisy_bits, helper_bits)]
    secret_bits = [
        1 if sum(codeword[i : i + rep]) > rep // 2 else 0
        for i in range(0, len(codeword), rep)
    ]
    packed = bytes(
        sum(secret_bits[i + b] << b for b in range(8))
        for i in range(0, len(secret_bits), 8)
    )
    return hashlib.sha256(packed).digest()


def _xor_keystream(key: bytes, page_id: int, data: bytes) -> bytes:
    stream = bytearray()
    blk = 0
    while len(stream) < len(data):
        stream.extend(hashlib.sha256(key + f":{page_id}:{blk}".encode()).digest())
        blk += 1
    return bytes(d ^ s for d, s in zip(data, stream[: len(data)]))


class SimpleFTLDrive:
    """模拟闪存转换层异地更新物理页残留与销毁主加密密钥的密码学擦除。"""

    def __init__(self, encrypted: bool = False, mek: bytes = b"") -> None:
        self.encrypted = encrypted
        self.mek: bytes | None = mek if encrypted else None
        self.phys_pages: list[tuple[int, bytes]] = []
        self.l2p: dict[int, int] = {}

    def write_lba(self, lba: int, data: bytes) -> None:
        pid = len(self.phys_pages)
        stored = _xor_keystream(self.mek, pid, data) if self.encrypted and self.mek else data
        self.l2p[lba] = pid
        self.phys_pages.append((pid, stored))

    def read_lba(self, lba: int) -> bytes | None:
        if lba not in self.l2p:
            return None
        pid = self.l2p[lba]
        raw = self.phys_pages[pid][1]
        if not self.encrypted:
            return raw
        return _xor_keystream(self.mek, pid, raw) if self.mek else None

    def crypto_erase(self) -> None:
        self.mek = None
