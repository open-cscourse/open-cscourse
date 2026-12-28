"""1.2.2 命令行与开发环境配套教学模型（纯 Python 标准库实现）。"""

WHITEOUT = ("__WHITEOUT__",)


def resolve_executable_in_path(cmd, path_env, exec_files):
    """按环境变量 PATH 从左至右依次检索拥有可执行权限的同名程序路径。"""
    if "/" in cmd:
        return cmd if cmd in exec_files else None
    for directory in path_env.split(":"):
        if not directory:
            continue
        candidate = directory.rstrip("/") + "/" + cmd
        if candidate in exec_files:
            return candidate
    return None


def stream_error_ip_counts(line_iter):
    """以惰性生成器串联模拟 grep ERROR | cut -f3 | sort | uniq -c 流式管道。"""
    err_lines = (ln for ln in line_iter if "ERROR" in ln)
    src_ips = (ln.split()[2] for ln in err_lines if len(ln.split()) >= 3)
    counts = {}
    for ip in src_ips:
        counts[ip] = counts.get(ip, 0) + 1
    return sorted(counts.items(), key=lambda kv: (-kv[1], kv[0]))


def eager_error_ip_counts(line_iter):
    """对比基线，一次性将全量日志与各步中间列表全部驻留内存后再统计频次。"""
    all_lines = list(line_iter)
    err_lines = [ln for ln in all_lines if "ERROR" in ln]
    src_ips = [ln.split()[2] for ln in err_lines if len(ln.split()) >= 3]
    peak_buffered_items = len(all_lines) + len(err_lines) + len(src_ips)
    counts = {}
    for ip in src_ips:
        counts[ip] = counts.get(ip, 0) + 1
    ranked = sorted(counts.items(), key=lambda kv: (-kv[1], kv[0]))
    return ranked, peak_buffered_items


def run_pipeline_step(stage_codes, next_action, errexit=True, pipefail=True):
    """模拟 Shell 管道退出状态码聚合以及 set -eo pipefail 的故障熔断行为。"""
    if pipefail:
        nonzero = [code for code in stage_codes if code != 0]
        pipe_status = nonzero[-1] if nonzero else 0
    else:
        pipe_status = stage_codes[-1]
    if errexit and pipe_status != 0:
        return {"status": pipe_status, "aborted": True, "ran_next": False}
    next_code = next_action()
    return {"status": next_code, "aborted": False, "ran_next": True}


class OverlayLayerFS:
    """模拟容器分层联合文件系统 OverlayFS 的自顶向下查找、写时复制与白障删除。"""

    def __init__(self, lower_layers):
        self._lowers = [dict(layer) for layer in lower_layers]
        self._upper = {}

    def read_file(self, path):
        """自顶层可写层向底层只读镜像层依次查找，遇到白障标记即视为已删除。"""
        if path in self._upper:
            val = self._upper[path]
            if val == WHITEOUT:
                raise FileNotFoundError(path)
            return val
        for layer in reversed(self._lowers):
            if path in layer:
                return layer[path]
        raise FileNotFoundError(path)

    def write_file(self, path, new_text, append=False):
        """写时复制（CoW），修改底层已有文件时先上拷至顶层可写层，底层保持只读。"""
        base = ""
        if append:
            try:
                base = self.read_file(path)
            except FileNotFoundError:
                base = ""
        self._upper[path] = base + new_text

    def delete_file(self, path):
        """删除文件时在顶层可写层写入白障遮蔽标记，不改动底层共享只读镜像。"""
        _ = self.read_file(path)
        self._upper[path] = WHITEOUT


def verify_locked_deps(lock_spec, runtime_env):
    """校验运行环境已安装包版本与哈希摘要是否同声明式锁文件严格一致。"""
    drifts = []
    for pkg, expected in sorted(lock_spec.items()):
        actual = runtime_env.get(pkg)
        if actual is None:
            drifts.append((pkg, "missing"))
        elif actual["version"] != expected["version"] or actual["sha256"] != expected["sha256"]:
            drifts.append((pkg, "mismatch"))
    return {"reproducible": len(drifts) == 0, "drifts": drifts}
