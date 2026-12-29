"""验证 9.1.6 侧信道与可信硬件配套代码与正文及幻灯片一致性 python3 test.py"""
import glob
import hashlib
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import sidechannel_tee_sim as sim

ok = True


def report(name: str, cond: bool, detail: str = "") -> None:
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 组相联缓存 Prime+Probe 跨域冲突驱逐检测（无需共享内存页）
cache_pp = sim.SetAssociativeCache(num_sets=64, ways=4, line_size=64)
target_set = 11
stride = 64 * 64  # 同一缓存组的不同标记地址步长 4096B
evict_addrs = [target_set * 64 + w * stride for w in range(4)]
same_set_victim = target_set * 64 + 9 * stride
other_set_victim = ((target_set + 5) % 64) * 64 + 9 * stride
ns_other, hit_other = sim.prime_probe_detect_set(cache_pp, evict_addrs, other_set_victim)
ns_same, hit_same = sim.prime_probe_detect_set(cache_pp, evict_addrs, same_set_victim)
report(
    "prime_probe_conflict_channel",
    (not hit_other) and ns_other == 4 * sim.HIT_NS and hit_same and ns_same >= 3 * sim.HIT_NS + sim.MISS_NS,
    f"other_ns={ns_other} same_ns={ns_same}",
)

# 2. Spectre 瞬态越界加载 + Flush+Reload 单字节还原，以及无分支数组下标掩码裁剪防御
cache_fr = sim.SetAssociativeCache(num_sets=256, ways=4, line_size=64)
public_arr = b"PUBLIC_ARRAY_16B"  # 长度 16（2 的幂）
secret_zone = b"K_TOP_SECRET_KEY"
mem_image = public_arr + secret_zone
probe_base = 0x100000
arch_ret = sim.victim_bounds_bypass(cache_fr, mem_image, idx=16, array_len=16, probe_base=probe_base)
leaked_byte = sim.flush_reload_recover(cache_fr, mem_image, leak_idx=16, array_len=16, probe_base=probe_base, mask_index=False)
masked_byte = sim.flush_reload_recover(cache_fr, mem_image, leak_idx=16, array_len=16, probe_base=probe_base, mask_index=True)
report(
    "spectre_flush_reload_and_masking",
    arch_ret is None and leaked_byte == ord("K") and masked_byte == ord("P"),
    f"arch_ret={arch_ret} leaked={chr(leaked_byte or 0)} masked={chr(masked_byte or 0)}",
)

# 3. 常数时间位掩码选择、全长异或字节比对与模幂乘法步数恒定性验证
sel_1 = sim.ct_select_u32(1, 0xCAFEBABE, 0xDEADBEEF)
sel_0 = sim.ct_select_u32(0, 0xCAFEBABE, 0xDEADBEEF)
eq_true = sim.ct_bytes_eq(b"tag-916-ok", b"tag-916-ok")
eq_false = sim.ct_bytes_eq(b"tag-916-ok", b"tag-916-no")
r_naive_low, steps_naive_low = sim.modexp_step_count(7, 0b0000_0000_0000_0001, 65537, bits=16, constant_time=False)
r_naive_high, steps_naive_high = sim.modexp_step_count(7, 0b1111_1111_1111_1111, 65537, bits=16, constant_time=False)
r_ct_low, steps_ct_low = sim.modexp_step_count(7, 0b0000_0000_0000_0001, 65537, bits=16, constant_time=True)
r_ct_high, steps_ct_high = sim.modexp_step_count(7, 0b1111_1111_1111_1111, 65537, bits=16, constant_time=True)
report(
    "constant_time_primitives",
    sel_1 == 0xCAFEBABE
    and sel_0 == 0xDEADBEEF
    and eq_true
    and (not eq_false)
    and r_naive_low == r_ct_low == pow(7, 1, 65537)
    and r_naive_high == r_ct_high == pow(7, 0xFFFF, 65537)
    and steps_naive_low < steps_naive_high
    and steps_ct_low == steps_ct_high == 32,
    f"naive_steps=({steps_naive_low},{steps_naive_high}) ct_steps=({steps_ct_low},{steps_ct_high})",
)

# 4. TPM 度量启动 PCR 单向顺序敏感扩展与带 Nonce 防重放远程证明
stages_clean = [b"boot_rom_v1", b"uefi_loader_v2", b"sev_hypervisor_v1", b"enclave_app_v3"]
stages_swapped = [b"boot_rom_v1", b"sev_hypervisor_v1", b"uefi_loader_v2", b"enclave_app_v3"]
stages_tampered = [b"boot_rom_v1", b"uefi_loader_v2", b"sev_hypervisor_v1", b"enclave_app_evil"]
pcr_clean = sim.tpm_pcr_extend_chain(stages_clean)
pcr_swapped = sim.tpm_pcr_extend_chain(stages_swapped)
pcr_tampered = sim.tpm_pcr_extend_chain(stages_tampered)
hw_key = b"chip-efuse-attestation-secret-916"
nonce_fresh = b"verifier-challenge-20261229-01"
nonce_old = b"verifier-challenge-20261228-99"
quote_sig = sim.create_attestation_quote(hw_key, pcr_clean, nonce_fresh)
att_ok = sim.verify_attestation_quote(hw_key, pcr_clean, nonce_fresh, quote_sig, pcr_clean, nonce_fresh)
att_replay = sim.verify_attestation_quote(hw_key, pcr_clean, nonce_old, sim.create_attestation_quote(hw_key, pcr_clean, nonce_old), pcr_clean, nonce_fresh)
att_tamper = sim.verify_attestation_quote(hw_key, pcr_tampered, nonce_fresh, sim.create_attestation_quote(hw_key, pcr_tampered, nonce_fresh), pcr_clean, nonce_fresh)
report(
    "measured_boot_and_remote_attestation",
    pcr_clean != pcr_swapped
    and pcr_clean != pcr_tampered
    and att_ok
    and (not att_replay)
    and (not att_tamper),
    f"att_ok={att_ok} replay_blocked={not att_replay} swap_diff={pcr_clean != pcr_swapped}",
)

# 5. SRAM PUF 模糊提取器热噪声纠错还原 256 位根密钥与异芯片唯一性验证
seed_128 = b"0123456789ABCDEF"  # 128 位种子 -> 896 位 7 重码字
chip_a_enroll = [(i * 73 + 19) % 2 for i in range(128 * 7)]
chip_b_enroll = [((i * 37 + 5) ^ (i >> 2)) % 2 for i in range(128 * 7)]
helper_a = sim.puf_fuzzy_enroll(chip_a_enroll, seed_128, rep=7)
# 给芯片 A 每个 7 位纠错分组注入至多 2 位高温热噪声翻转（约 28% 极限以内，含典型 4% 漂移）
chip_a_noisy = list(chip_a_enroll)
for blk in range(128):
    chip_a_noisy[blk * 7 + 1] ^= 1
    if blk % 3 == 0:
        chip_a_noisy[blk * 7 + 5] ^= 1
key_a_clean = sim.puf_fuzzy_reconstruct(chip_a_enroll, helper_a, rep=7)
key_a_noisy = sim.puf_fuzzy_reconstruct(chip_a_noisy, helper_a, rep=7)
key_b_wrong = sim.puf_fuzzy_reconstruct(chip_b_enroll, helper_a, rep=7)
report(
    "sram_puf_fuzzy_extractor",
    key_a_clean == hashlib.sha256(seed_128).digest()
    and key_a_noisy == key_a_clean
    and key_b_wrong != key_a_clean,
    f"noisy_recovered={key_a_noisy == key_a_clean} clone_rejected={key_b_wrong != key_a_clean}",
)

# 6. 闪存 FTL 逻辑覆写物理页明文残留对比自加密盘密码学擦除
plain_ssd = sim.SimpleFTLDrive(encrypted=False)
secret_payload = b"MASTER_DISK_PLAINTEXT_SECRET_916"
plain_ssd.write_lba(42, secret_payload)
plain_ssd.write_lba(42, b"\x00" * len(secret_payload))  # 逻辑覆写全零
raw_remnant_found = any(secret_payload in page_bytes for _, page_bytes in plain_ssd.phys_pages)

sed_ssd = sim.SimpleFTLDrive(encrypted=True, mek=b"sed-256bit-media-encryption-key!")
sed_ssd.write_lba(42, secret_payload)
sed_before = sed_ssd.read_lba(42)
raw_sed_leak = any(secret_payload in page_bytes for _, page_bytes in sed_ssd.phys_pages)
sed_ssd.crypto_erase()
sed_after = sed_ssd.read_lba(42)
report(
    "ftl_remanence_vs_crypto_erase",
    plain_ssd.read_lba(42) == b"\x00" * len(secret_payload)
    and raw_remnant_found
    and sed_before == secret_payload
    and (not raw_sed_leak)
    and sed_after is None,
    f"plain_ftl_remnant={raw_remnant_found} sed_after_erase={sed_after}",
)

# 7. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
srcs = [open(f, encoding="utf-8").read() for f in glob.glob("*.py")]
srcs += [re.sub(r"(\S)[ \t]+#.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md):
        continue
    for blk in re.findall(r"```python\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            report("verbatim_" + os.path.basename(md), False, blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
