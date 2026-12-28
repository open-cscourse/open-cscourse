"""3.4.3 新型存储器与内存计算教学示意模型，涵盖差分翻转写、持久内存一致性、存内批量运算与近存卸载边界。"""


def diff_flip_n_write(old_word, new_word, old_inv=0, width_bits=64):
    """结合读后差分比较与 Flip-N-Write 编码，将单次 NVM 写入的物理翻转比特数压至宽度的一半以内。"""
    mask = (1 << width_bits) - 1
    actual_old_raw = (old_word ^ mask) if old_inv else old_word
    diff_direct = bin((actual_old_raw ^ new_word) & mask).count("1") + (old_inv ^ 0)
    inv_candidate = (~new_word) & mask
    diff_invert = bin((actual_old_raw ^ inv_candidate) & mask).count("1") + (old_inv ^ 1)
    if diff_invert < diff_direct:
        return inv_candidate, 1, diff_invert
    return new_word & mask, 0, diff_direct


class PersistentMemorySim:
    """刻画易失 CPU 写回缓存与非易失持久内存介质之间的乱序驱逐陷阱及 clwb + sfence 持久化原语。"""

    def __init__(self, initial_media=None):
        self.pm_media = dict(initial_media or {})
        self.volatile_cache = {}
        self.dirty_keys = set()
        self.pending_wb = []

    def store(self, key, value):
        """常规 CPU 存储指令仅修改易失缓存行并标脏，掉电即丢失且硬件可能按任意顺序后台驱逐。"""
        self.volatile_cache[key] = value
        self.dirty_keys.add(key)

    def load(self, key):
        """优先命中易失缓存，未命中时从持久内存介质读取。"""
        if key in self.volatile_cache:
            return self.volatile_cache[key]
        return self.pm_media.get(key)

    def clwb(self, key):
        """模拟 clwb 指令，将脏缓存行排入写回队列且不失效本地缓存副本，需配合 sfence 保证持久化顺序。"""
        if key in self.dirty_keys:
            self.pending_wb.append((key, self.volatile_cache[key]))
            self.dirty_keys.remove(key)

    def sfence(self):
        """模拟 sfence 存储栅栏，排空此前已发起的写回队列，确保数据抵达 ADR 持久化域后再放行后续写入。"""
        for key, val in self.pending_wb:
            self.pm_media[key] = val
        self.pending_wb.clear()

    def simulate_power_crash(self, background_evicted=()):
        """模拟突发掉电，仅掉电前被硬件随机后台驱逐的脏行落入介质，其余易失缓存与未栅栏写回全部丢失。"""
        for key in background_evicted:
            if key in self.dirty_keys:
                self.pm_media[key] = self.volatile_cache[key]
        self.volatile_cache.clear()
        self.dirty_keys.clear()
        self.pending_wb.clear()


def pm_wal_update_record(pm, new_payload, new_valid=1, crash_stage=None):
    """利用预写撤销日志（Undo WAL）配合 clwb 与 sfence 原子更新持久内存中的 (payload, valid) 记录。"""
    pm.store("undo_payload", pm.load("payload"))
    pm.store("undo_valid", pm.load("valid"))
    pm.clwb("undo_payload")
    pm.clwb("undo_valid")
    pm.sfence()
    pm.store("log_active", 1)
    pm.clwb("log_active")
    pm.sfence()
    if crash_stage == "after_log_commit":
        pm.simulate_power_crash()
        return
    pm.store("payload", new_payload)
    pm.clwb("payload")
    pm.sfence()
    if crash_stage == "mid_in_place_update":
        pm.simulate_power_crash(background_evicted=("valid",))
        return
    pm.store("valid", new_valid)
    pm.clwb("valid")
    pm.sfence()
    pm.store("log_active", 0)
    pm.clwb("log_active")
    pm.sfence()


def pm_recover_record(pm):
    """崩溃重启后检查预写日志活跃标志，幂等回滚半途中断的原地更新以恢复崩溃一致性。"""
    if pm.pm_media.get("log_active", 0) == 1:
        pm.pm_media["payload"] = pm.pm_media["undo_payload"]
        pm.pm_media["valid"] = pm.pm_media["undo_valid"]
        pm.pm_media["log_active"] = 0
    return pm.pm_media["payload"], pm.pm_media["valid"]


class DramSubarrayPUM:
    """模拟单个 DRAM 子阵列内的 RowClone 整行拷贝及 Ambit 三行激活电荷共享按位逻辑运算。"""

    def __init__(self, num_rows=16, row_bits=32768):
        self.row_bits = row_bits
        self.mask = (1 << row_bits) - 1
        self.rows = [0] * num_rows
        self.zero_row = 0
        self.one_row = self.mask
        self.subarray_activations = 0
        self.saved_bus_bytes = 0

    def rowclone_copy(self, src_val, dst_idx):
        """同一子阵列内经灵敏放大器锁存值直接覆写目标行，跳过片外 64 位内存通道。"""
        self.rows[dst_idx] = src_val & self.mask
        self.subarray_activations += 2
        self.saved_bus_bytes += (self.row_bits // 8) * 2

    @staticmethod
    def tra_delta_v_ratio(num_ones, cs_ff=25.0, cbl_ff=200.0):
        """计算三行同时激活（TRA）电荷共享后位线相对 Vdd/2 的归一化压差偏移比例。"""
        if num_ones not in (0, 1, 2, 3):
            raise ValueError("num_ones must be in {0, 1, 2, 3}")
        return round(((2 * num_ones - 3) * cs_ff) / (3.0 * cs_ff + cbl_ff), 4)

    def ambit_maj3(self, val_a, val_b, val_c):
        """三行电荷共享原生实现全行并行多数表决门 MAJ(A, B, C) = AB + BC + CA。"""
        self.subarray_activations += 1
        self.saved_bus_bytes += (self.row_bits // 8) * 4
        return ((val_a & val_b) | (val_b & val_c) | (val_c & val_a)) & self.mask

    def ambit_and(self, val_a, val_b):
        """将控制行固定为全 0 行，由多数表决门导出按位与 AND(A, B) = MAJ(A, B, 0)。"""
        return self.ambit_maj3(val_a, val_b, self.zero_row)

    def ambit_or(self, val_a, val_b):
        """将控制行固定为全 1 行，由多数表决门导出按位或 OR(A, B) = MAJ(A, B, 1)。"""
        return self.ambit_maj3(val_a, val_b, self.one_row)

    def ambit_not(self, val_a):
        """借助双触点单元（DCC）引出差分灵敏放大器的互补位线电平，完成整行按位取反。"""
        self.subarray_activations += 1
        self.saved_bus_bytes += (self.row_bits // 8) * 2
        return (~val_a) & self.mask


def analog_crossbar_mvm(v_in, g_pos, g_neg, adc_bits=8, i_max=32.0):
    """基于欧姆定律与基尔霍夫电流定律模拟差分阻变交叉阵列的矩阵向量乘及有限位宽 ADC 量化输出。"""
    cols = len(g_pos[0])
    levels = (1 << (adc_bits - 1)) - 1
    step = i_max / levels
    out = []
    for j in range(cols):
        i_col = sum(v_in[i] * (g_pos[i][j] - g_neg[i][j]) for i in range(len(v_in)))
        clipped = max(-i_max, min(i_max, i_col))
        q_code = round(clipped / step)
        out.append(round(q_code * step, 4))
    return out


def evaluate_pnm_offload(
    data_bytes, ops_per_byte, llc_hit_rate=0.05, host_bw_gbs=100.0, pnm_bw_gbs=800.0,
    host_gflops=4000.0, pnm_gflops=512.0, flush_dirty_ratio=0.05, reduce_ratio=0.01,
):
    """基于缓存命中率、算术强度与一致性通信开销，核算近存计算相对主机执行的加速比与能效比。"""
    total_ops = data_bytes * ops_per_byte
    host_offchip_bytes = data_bytes * (1.0 - llc_hit_rate)
    t_host = max(host_offchip_bytes / (host_bw_gbs * 1e9), total_ops / (host_gflops * 1e9))
    e_host = host_offchip_bytes * 8 * 120e-12 + total_ops * 2.0e-12
    pnm_offchip_bytes = data_bytes * (flush_dirty_ratio + reduce_ratio)
    t_pnm = pnm_offchip_bytes / (host_bw_gbs * 1e9) + max(data_bytes / (pnm_bw_gbs * 1e9), total_ops / (pnm_gflops * 1e9))
    e_pnm = pnm_offchip_bytes * 8 * 120e-12 + data_bytes * 8 * 18e-12 + total_ops * 1.5e-12
    return round(t_host / t_pnm, 2), round(e_host / e_pnm, 2)
