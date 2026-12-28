"""验证 3.4.3 新型存储器与内存计算配套代码与正文一致性，运行方式为 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import nvm_pim_sim as nps

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. NVM 差分写与 Flip-N-Write 磨损抑制
raw_w, inv_f, flips_worst = nps.diff_flip_n_write(0x0000_0000_0000_0000, 0xFFFF_FFFF_FFFF_FFFF, old_inv=0, width_bits=64)
_, inv_44, flips_44 = nps.diff_flip_n_write(0x0, (1 << 44) - 1, old_inv=0, width_bits=64)
report(
    "nvm_flip_n_write_endurance",
    inv_f == 1 and flips_worst == 1 and inv_44 == 1 and flips_44 == 21,
    f"worst_flips={flips_worst} flips_44bit_to={flips_44}",
)

# 2. 持久内存崩溃一致性与预写撤销日志（Undo WAL + clwb + sfence）
pm_bad = nps.PersistentMemorySim({"payload": 100, "valid": 0})
pm_bad.store("payload", 999)
pm_bad.store("valid", 1)
pm_bad.simulate_power_crash(background_evicted=("valid",))
corrupted = pm_bad.pm_media["valid"] == 1 and pm_bad.pm_media["payload"] == 100

pm_safe = nps.PersistentMemorySim({"payload": 100, "valid": 0, "log_active": 0})
nps.pm_wal_update_record(pm_safe, new_payload=999, new_valid=1, crash_stage="mid_in_place_update")
rec_payload, rec_valid = nps.pm_recover_record(pm_safe)
nps.pm_wal_update_record(pm_safe, new_payload=999, new_valid=1, crash_stage=None)
ok_payload, ok_valid = nps.pm_recover_record(pm_safe)
report(
    "pmem_crash_consistency_wal",
    corrupted and (rec_payload, rec_valid) == (100, 0) and (ok_payload, ok_valid) == (999, 1),
    f"unguarded_corrupted={corrupted} recovered={(rec_payload, rec_valid)} committed={(ok_payload, ok_valid)}",
)

# 3. DRAM 子阵列 PUM（RowClone 与 Ambit 三行激活电荷共享）
pum = nps.DramSubarrayPUM(num_rows=8, row_bits=64)
dv0, dv1, dv2, dv3 = [pum.tra_delta_v_ratio(k) for k in range(4)]
a_vec = 0xF0F0_AA55_1234_5678
b_vec = 0xFF00_55AA_9ABC_DEF0
pum.rowclone_copy(a_vec, 0)
pum.rowclone_copy(b_vec, 1)
r_and = pum.ambit_and(pum.rows[0], pum.rows[1])
r_or = pum.ambit_or(pum.rows[0], pum.rows[1])
r_xor = pum.ambit_and(r_or, pum.ambit_not(r_and))
report(
    "dram_pum_rowclone_and_ambit",
    dv0 < dv1 < 0 < dv2 < dv3
    and r_and == (a_vec & b_vec)
    and r_or == (a_vec | b_vec)
    and r_xor == (a_vec ^ b_vec),
    f"tra_dv=({dv0},{dv1},{dv2},{dv3}) xor_match={r_xor == (a_vec ^ b_vec)}",
)

# 4. 模拟阻变交叉阵列（Analog Crossbar）差分电导矩阵向量乘与低比特 ADC 量化误差
v_in = [1.0, 2.0, -1.5]
g_pos = [[3.0, 0.5], [1.0, 4.0], [2.5, 0.0]]
g_neg = [[1.0, 2.5], [0.0, 1.0], [0.5, 2.0]]
exact_col0 = 1.0 * 2.0 + 2.0 * 1.0 + (-1.5) * 2.0  # 1.0
exact_col1 = 1.0 * (-2.0) + 2.0 * 3.0 + (-1.5) * (-2.0)  # 7.0
out_8b = nps.analog_crossbar_mvm(v_in, g_pos, g_neg, adc_bits=8, i_max=16.0)
out_3b = nps.analog_crossbar_mvm(v_in, g_pos, g_neg, adc_bits=3, i_max=16.0)
err_8b = max(abs(out_8b[0] - exact_col0), abs(out_8b[1] - exact_col1))
err_3b = max(abs(out_3b[0] - exact_col0), abs(out_3b[1] - exact_col1))
report(
    "analog_crossbar_kcl_and_adc",
    err_8b < 0.07 and err_3b > err_8b,
    f"exact={(exact_col0, exact_col1)} out_8b={out_8b} out_3b={out_3b}",
)

# 5. 近存计算（PNM）卸载收益边界（低算术强度流式核 vs 高算术强度 GEMM vs 高缓存命中负载）
gb = 1024 ** 3
sp_gemv, en_gemv = nps.evaluate_pnm_offload(data_bytes=gb, ops_per_byte=1.0, llc_hit_rate=0.02)
sp_gemm, _ = nps.evaluate_pnm_offload(data_bytes=gb, ops_per_byte=64.0, llc_hit_rate=0.02)
sp_cached, _ = nps.evaluate_pnm_offload(data_bytes=16 * 1024 * 1024, ops_per_byte=1.0, llc_hit_rate=0.95)
report(
    "pnm_offload_roofline_boundary",
    sp_gemv > 3.5 and en_gemv > 4.5 and sp_gemm < 0.3 and sp_cached < 0.3,
    f"gemv_speedup={sp_gemv}x gemv_energy={en_gemv}x gemm_speedup={sp_gemm}x cached_speedup={sp_cached}x",
)

# 6. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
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
