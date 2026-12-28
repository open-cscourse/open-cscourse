"""验证 1.2.2 命令行与开发环境配套代码与正文一致性：python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import dev_env_sim as des

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. PATH 按序检索与虚拟环境前置目录遮蔽（shadowing）测试
exec_set = {"/usr/bin/python3", "/usr/local/bin/python3", "/home/dev/.venv/bin/python3"}
sys_path = "/usr/local/bin:/usr/bin:/bin"
venv_path = "/home/dev/.venv/bin:" + sys_path
hit_sys = des.resolve_executable_in_path("python3", sys_path, exec_set)
hit_venv = des.resolve_executable_in_path("python3", venv_path, exec_set)
miss_cmd = des.resolve_executable_in_path("nvcc", venv_path, exec_set)
report(
    "path_shadowing_resolution",
    hit_sys == "/usr/local/bin/python3"
    and hit_venv == "/home/dev/.venv/bin/python3"
    and miss_cmd is None,
    f"sys={hit_sys} venv={hit_venv}",
)

# 2. 流式生成器管道与一次性全量驻留批处理的一致性及缓冲规模对比
def gen_logs(n):
    ips = ("10.0.0.1", "10.0.0.2", "10.0.0.3")
    for i in range(n):
        lvl = "ERROR" if i % 4 == 0 else "INFO"
        yield f"2026-10-01T12:00:00Z {lvl} {ips[i % 3]} worker_timeout\n"


N_LOGS = 12000
stream_res = des.stream_error_ip_counts(gen_logs(N_LOGS))
eager_res, eager_peak = des.eager_error_ip_counts(gen_logs(N_LOGS))
report(
    "streaming_vs_eager_pipeline",
    stream_res == eager_res and sum(cnt for _, cnt in stream_res) == 3000 and eager_peak == 18000,
    f"top={stream_res[0]} eager_buffered={eager_peak} stream_dict_keys={len(stream_res)}",
)

# 3. Shell 严格模式 set -eo pipefail 拦截管道上游非零退出码测试
side_effects = []
loose = des.run_pipeline_step([2, 0], lambda: side_effects.append("cleaned") or 0, errexit=True, pipefail=False)
strict = des.run_pipeline_step([2, 0], lambda: side_effects.append("cleaned_strict") or 0, errexit=True, pipefail=True)
report(
    "strict_shell_errexit_pipefail",
    (not loose["aborted"])
    and loose["ran_next"]
    and strict["aborted"]
    and strict["status"] == 2
    and side_effects == ["cleaned"],
    f"loose={loose} strict={strict}",
)

# 4. 容器 OverlayFS 写时复制（CoW）跨容器底层只读共享隔离测试
base_os = {"/etc/ld.so.conf": "/usr/lib\n", "/usr/bin/gcc": "ELF_GCC_13"}
toolchain_layer = {"/etc/profile": "PATH=/opt/cuda/bin:$PATH\n"}
c1 = des.OverlayLayerFS([base_os, toolchain_layer])
c2 = des.OverlayLayerFS([base_os, toolchain_layer])
c1.write_file("/etc/ld.so.conf", "/opt/custom/lib\n", append=True)
report(
    "overlayfs_cow_isolation",
    c1.read_file("/etc/ld.so.conf") == "/usr/lib\n/opt/custom/lib\n"
    and c2.read_file("/etc/ld.so.conf") == "/usr/lib\n"
    and base_os["/etc/ld.so.conf"] == "/usr/lib\n",
    "container1 CoW isolated from container2 and read-only base layer",
)

# 5. 容器 OverlayFS 白障删除（Whiteout）与重新创建文件测试
c1.delete_file("/usr/bin/gcc")
deleted_in_c1 = False
try:
    c1.read_file("/usr/bin/gcc")
except FileNotFoundError:
    deleted_in_c1 = True
still_in_c2 = c2.read_file("/usr/bin/gcc") == "ELF_GCC_13"
c1.write_file("/usr/bin/gcc", "ELF_GCC_14_CUSTOM")
recreated_ok = c1.read_file("/usr/bin/gcc") == "ELF_GCC_14_CUSTOM"
report(
    "overlayfs_whiteout_delete",
    deleted_in_c1 and still_in_c2 and recreated_ok,
    f"deleted_c1={deleted_in_c1} intact_c2={still_in_c2} recreated={recreated_ok}",
)

# 6. 声明式依赖锁文件版本与哈希漂移检测测试
lock = {
    "numpy": {"version": "2.1.2", "sha256": "aa11bb22"},
    "triton": {"version": "3.1.0", "sha256": "cc33dd44"},
}
exact_env = {
    "numpy": {"version": "2.1.2", "sha256": "aa11bb22"},
    "triton": {"version": "3.1.0", "sha256": "cc33dd44"},
}
drifted_env = {
    "numpy": {"version": "2.2.0", "sha256": "ff99ee88"},
}
chk_ok = des.verify_locked_deps(lock, exact_env)
chk_bad = des.verify_locked_deps(lock, drifted_env)
report(
    "deterministic_lockfile_verify",
    chk_ok["reproducible"] and (not chk_bad["reproducible"]) and len(chk_bad["drifts"]) == 2,
    f"drifts={chk_bad['drifts']}",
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
