"""7.3.1 AI 编译器的动机、多层表示与编译基础教学示意代码。

纯 Python 标准库实现以下四个核心机制模型。
1. M x N 两两手工适配算子库与 M + N 共享多层中间表示的工程复杂度对比。
2. MLIR 风格多方言并存与渐进式部分下降流水线模拟。
3. 跨层编译容器 IRModule 中计算图节点向厂商外部库调用与融合张量循环程序的逐步演化。
4. 平坦偏移表零拷贝内存映射（FlatBuffers / safetensors 思路）对比树式变长标签流反序列化。
"""
import struct


def adaptation_engineering_cost(num_frontends, ops_per_frontend, num_backends, core_ir_ops=32):
    """定量对比两两手工适配算子库与共享中间表示漏斗的适配开发工作量。"""
    total_frontend_ops = num_frontends * ops_per_frontend
    pairwise_kernels = total_frontend_ops * num_backends
    shared_ir_mappings = total_frontend_ops + core_ir_ops * num_backends
    saving_ratio = pairwise_kernels / shared_ir_mappings
    return {
        "pairwise_kernels": pairwise_kernels,
        "shared_ir_mappings": shared_ir_mappings,
        "saving_ratio": round(saving_ratio, 2),
    }


def progressive_dialect_lower(high_level_ops):
    """模拟多方言中间表示从高层张量图逐步部分下降为混合外部调用与底层指令的过程。"""
    stages = [list(high_level_ops)]
    # 第一步将高层图方言下降为结构化线性代数方言，并把相邻逐元素算子合并进同一结构化区域
    s1 = []
    i = 0
    while i < len(high_level_ops):
        if i + 1 < len(high_level_ops) and high_level_ops[i : i + 2] == ["tosa.add", "tosa.relu"]:
            s1.append("linalg.generic_bias_relu")
            i += 2
        elif high_level_ops[i] == "tosa.matmul":
            s1.append("linalg.matmul")
            i += 1
        else:
            s1.append(high_level_ops[i])
            i += 1
    stages.append(s1)

    # 第二步在同一模块内执行按需分流，矩阵乘绑定外部库方言，融合算子下降为结构化循环方言
    s2 = []
    for op in s1:
        if op == "linalg.matmul":
            s2.append("func.call_extern_gemm")
        elif op == "linalg.generic_bias_relu":
            s2.append("scf.for_bias_relu")
        else:
            s2.append(op)
    stages.append(s2)

    # 第三步仅把剩余循环方言继续下降至底层指令集方言，外部调用接口保持原样并存
    s3 = ["llvm.loop_bias_relu" if op == "scf.for_bias_relu" else op for op in s2]
    stages.append(s3)
    return stages


def vendor_matmul_lib(a_mat, b_mat, m_dim, n_dim, k_dim):
    """模拟预编译的高性能外部厂商矩阵乘算子库函数。"""
    out = [0.0] * (m_dim * n_dim)
    for i in range(m_dim):
        for j in range(n_dim):
            acc = 0.0
            for p in range(k_dim):
                acc += a_mat[i * k_dim + p] * b_mat[p * n_dim + j]
            out[i * n_dim + j] = acc
    return out


def fused_bias_relu_tir(mm_buf, bias_vec, out_buf, m_dim, n_dim):
    """张量程序显式双重循环，单次遍历完成偏置相加与激活写出。"""
    for i in range(m_dim):
        for j in range(n_dim):
            val = mm_buf[i * n_dim + j] + bias_vec[j]
            out_buf[i * n_dim + j] = val if val > 0.0 else 0.0


class CrossLayerIRModule:
    """同模块容纳计算图节点、张量循环函数与外部库符号的跨层容器。"""

    def __init__(self, graph_steps):
        self.graph_steps = list(graph_steps)
        self.tir_functions = {}
        self.extern_libs = {}

    def lower_matmul_and_fuse_epilogue(self):
        """矩阵乘改写为外部库分派，偏置与激活合并为张量循环函数。"""
        self.extern_libs["vendor_gemm"] = vendor_matmul_lib
        self.tir_functions["fused_bias_relu"] = fused_bias_relu_tir
        self.graph_steps = [
            ("call_extern", "vendor_gemm"),
            ("call_tir", "fused_bias_relu"),
        ]

    def execute(self, x_buf, w_buf, bias_buf, m_dim, n_dim, k_dim):
        """执行当前模块并统计需要落回片外全局存储的中间与输出张量缓冲区写入次数。"""
        global_buffer_writes = 0
        cur = None
        for kind, target in self.graph_steps:
            if kind == "graph_op" and target == "matmul":
                cur = vendor_matmul_lib(x_buf, w_buf, m_dim, n_dim, k_dim)
                global_buffer_writes += 1
            elif kind == "graph_op" and target == "bias_add":
                cur = [cur[i * n_dim + j] + bias_buf[j] for i in range(m_dim) for j in range(n_dim)]
                global_buffer_writes += 1
            elif kind == "graph_op" and target == "relu":
                cur = [v if v > 0.0 else 0.0 for v in cur]
                global_buffer_writes += 1
            elif kind == "call_extern":
                cur = self.extern_libs[target](x_buf, w_buf, m_dim, n_dim, k_dim)
                global_buffer_writes += 1
            elif kind == "call_tir":
                out_buf = [0.0] * (m_dim * n_dim)
                self.tir_functions[target](cur, bias_buf, out_buf, m_dim, n_dim)
                cur = out_buf
                global_buffer_writes += 1
        return cur, global_buffer_writes


def pack_flat_tensor_archive(named_tensors):
    """构造带定长偏移目录表的平坦权重归档以支持零拷贝直读。"""
    entries = list(named_tensors.items())
    # 头部含 4 字节张量数与每项 24 字节的定长偏移目录
    header_size = 4 + 24 * len(entries)
    dir_chunks = [struct.pack("<I", len(entries))]
    payload_chunks = []
    cur_offset = header_size
    for name, values in entries:
        raw_name = name.encode("utf-8")[:16].ljust(16, b"\x00")
        raw_data = struct.pack(f"<{len(values)}f", *values)
        dir_chunks.append(struct.pack("<16sII", raw_name, cur_offset, len(values)))
        payload_chunks.append(raw_data)
        cur_offset += len(raw_data)
    return b"".join(dir_chunks) + b"".join(payload_chunks)


def zero_copy_slice_tensor(buffer_obj, target_name):
    """扫描定长偏移目录表，以零拷贝内存视图直接切片目标张量。"""
    view = memoryview(buffer_obj)
    (num_tensors,) = struct.unpack_from("<I", view, 0)
    for idx in range(num_tensors):
        raw_name, byte_offset, count = struct.unpack_from("<16sII", view, 4 + idx * 24)
        name = raw_name.rstrip(b"\x00").decode("utf-8")
        if name == target_name:
            return view[byte_offset : byte_offset + count * 4], count
    raise KeyError(target_name)


def pack_tlv_stream(named_tensors):
    """构造传统的变长标签长度值字节流，读取末端张量时必须从头顺序解析整条记录链。"""
    chunks = []
    for name, values in named_tensors.items():
        name_bytes = name.encode("utf-8")
        payload = struct.pack(f"<{len(values)}f", *values)
        chunks.append(struct.pack("<HI", len(name_bytes), len(values)) + name_bytes + payload)
    return b"".join(chunks)


def parse_tlv_stream_all(stream_bytes):
    """顺序遍历变长字节流并在主机堆内存中逐一反序列化构造全部张量列表对象。"""
    pos = 0
    parsed = {}
    scanned_records = 0
    while pos < len(stream_bytes):
        name_len, count = struct.unpack_from("<HI", stream_bytes, pos)
        pos += 6
        name = stream_bytes[pos : pos + name_len].decode("utf-8")
        pos += name_len
        parsed[name] = list(struct.unpack_from(f"<{count}f", stream_bytes, pos))
        pos += count * 4
        scanned_records += 1
    return parsed, scanned_records
