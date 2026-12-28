"""验证 1.1.1 计算机系统概观与设计原则配套代码与正文一致性：python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import system_principles as sp

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 存储程序基础加载-相加-存储循环：指令与数据同处单一线性数组 mem
mem_basic = [0] * 16
mem_basic[0] = sp.encode_inst(sp.OP_LOAD, 8)
mem_basic[1] = sp.encode_inst(sp.OP_ADD, 9)
mem_basic[2] = sp.encode_inst(sp.OP_STORE, 10)
mem_basic[3] = sp.encode_inst(sp.OP_HALT, 0)
mem_basic[8] = 19
mem_basic[9] = 23
acc1, steps1 = sp.run_stored_program(mem_basic)
report(
    "stored_program_basic",
    acc1 == 42 and mem_basic[10] == 42 and steps1 == 4,
    f"acc={acc1} mem[10]={mem_basic[10]} steps={steps1}",
)

# 2. 存储程序“指令即数据”自修改寻址：无变址寄存器时靠修改内存中加载指令的地址字段遍历数组求和
# 数组存放在 mem[20..23] = [10, 20, 30, 40]，循环每次把 mem[1] 处的 ADD 指令字当作整数加 1
mem_loop = [0] * 32
mem_loop[0] = sp.encode_inst(sp.OP_LOAD, 15)   # acc = sum
mem_loop[1] = sp.encode_inst(sp.OP_ADD, 20)    # acc += mem[ptr]（该指令字本身将被当作数据递增）
mem_loop[2] = sp.encode_inst(sp.OP_STORE, 15)  # sum = acc
mem_loop[3] = sp.encode_inst(sp.OP_LOAD, 1)    # 把 mem[1] 处的指令字读入累加器
mem_loop[4] = sp.encode_inst(sp.OP_ADD, 16)    # 指令字地址字段 + 1
mem_loop[5] = sp.encode_inst(sp.OP_STORE, 1)   # 写回 mem[1]，下轮将读取下一个数组元素
mem_loop[6] = sp.encode_inst(sp.OP_LOAD, 17)   # 读取剩余计数 count
mem_loop[7] = sp.encode_inst(sp.OP_SUB, 16)    # count -= 1
mem_loop[8] = sp.encode_inst(sp.OP_STORE, 17)  # 写回 count
mem_loop[9] = sp.encode_inst(sp.OP_JNZ, 0)     # 若 count != 0 跳回入口 0
mem_loop[10] = sp.encode_inst(sp.OP_LOAD, 15)  # 把最终 sum 装入 acc
mem_loop[11] = sp.encode_inst(sp.OP_HALT, 0)
mem_loop[15] = 0   # sum 初始为 0
mem_loop[16] = 1   # 常数 1
mem_loop[17] = 4   # 数组长度 4
for idx, val in enumerate((10, 20, 30, 40)):
    mem_loop[20 + idx] = val
acc2, steps2 = sp.run_stored_program(mem_loop)
report(
    "stored_program_inst_as_data",
    acc2 == 100 and mem_loop[15] == 100 and (mem_loop[1] & 0xFFF) == 24,
    f"sum={acc2} final_inst_addr={mem_loop[1] & 0xFFF} steps={steps2}",
)

# 3. 阿姆达尔定律：90% 耗时部分加速 100 倍整体仅约 9.1743 倍，理论上界为 10 倍
s_100, s_ceil = sp.amdahl_speedup(0.90, 100.0)
report(
    "amdahl_law_bounds",
    abs(s_100 - 9.1743) < 1e-3 and abs(s_ceil - 10.0) < 1e-6,
    f"speedup_100x={s_100}x ceiling={s_ceil}x",
)

# 4. 存储层次抽象泄漏：一级缓存命中率从 99% 降至 90%（命中 1ns，缺失代价 100ns），平均延迟恶化 5.5 倍
t_99 = sp.avg_access_time_ns(0.99, hit_ns=1.0, miss_penalty_ns=100.0)
t_90 = sp.avg_access_time_ns(0.90, hit_ns=1.0, miss_penalty_ns=100.0)
ratio = t_90 / t_99
report(
    "leaky_cache_latency",
    abs(t_99 - 2.0) < 1e-9 and abs(t_90 - 11.0) < 1e-9 and abs(ratio - 5.5) < 1e-9,
    f"t99={t_99}ns t90={t_90}ns ratio={ratio}x",
)

# 5. 多层命名晚绑定与旁路快表：物理槽位热迁移对上层调用者零改动且自动刷新快表
ns = sp.IndirectionNamespace()
h_weights, old_slot = ns.bind("llm.layer0.wq", [1, 2, 3, 4])
first_read = ns.read("llm.layer0.wq")
second_read = ns.read("llm.layer0.wq")  # 命中旁路快表
ns.migrate(h_weights, "gpu1_hbm_slot99")
after_mig = ns.read("llm.layer0.wq")    # 快表已失效，重新查表定位新槽位
report(
    "indirection_live_migration",
    first_read == [1, 2, 3, 4]
    and second_read == [1, 2, 3, 4]
    and after_mig == [1, 2, 3, 4]
    and ns.cache_hits == 1
    and ns.table_walks == 2
    and old_slot not in ns.phys_storage,
    f"hits={ns.cache_hits} walks={ns.table_walks} new_slot=gpu1_hbm_slot99",
)

# 6. 依托间接层的写时复制（Copy-on-Write）：克隆初期共享同一物理槽位，写入时才解耦分配新槽位
ns.clone_cow("llm.layer0.wq", "worker_fork.wq")
slot_before_a = ns.handle_to_slot[ns.name_to_handle["llm.layer0.wq"]]
slot_before_b = ns.handle_to_slot[ns.name_to_handle["worker_fork.wq"]]
shared_ok = (slot_before_a == slot_before_b) and (ns.ref_count[slot_before_a] == 2)
ns.write("worker_fork.wq", [9, 9, 9, 9])
slot_after_b = ns.handle_to_slot[ns.name_to_handle["worker_fork.wq"]]
report(
    "indirection_copy_on_write",
    shared_ok
    and slot_after_b != slot_before_a
    and ns.read("llm.layer0.wq") == [1, 2, 3, 4]
    and ns.read("worker_fork.wq") == [9, 9, 9, 9],
    f"shared_before={shared_ok} decoupled_slot={slot_after_b}",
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
