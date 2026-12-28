"""验证 7.4.3 卷积算法与优化配套代码与正文一致性。运行方式为 python3 test.py"""
import glob
import math
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import conv_opt as co

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


def nchw_to_nhwc(buf, N, C, H, W):
    out = [0.0] * (N * H * W * C)
    for n in range(N):
        for c in range(C):
            for h in range(H):
                for w in range(W):
                    out[((n * H + h) * W + w) * C + c] = buf[((n * C + c) * H + h) * W + w]
    return out


def oihw_to_ohwi(buf, Cout, Cin, Kh, Kw):
    out = [0.0] * (Cout * Kh * Kw * Cin)
    for o in range(Cout):
        for i in range(Cin):
            for r in range(Kh):
                for s in range(Kw):
                    out[((o * Kh + r) * Kw + s) * Cin + i] = buf[((o * Cin + i) * Kh + r) * Kw + s]
    return out


# 1. 带零填充、跨步与膨胀（pad=2, stride=2, dilation=2）的直接卷积与显式 Im2Col 等价核验
N, Cin, H, W = 2, 5, 11, 13
Cout, Kh, Kw = 7, 3, 3
pad, stride, dilation = 2, 2, 2
x = [((i * 7 + 3) % 19 - 9) * 0.125 for i in range(N * Cin * H * W)]
w = [((i * 11 + 5) % 17 - 8) * 0.25 for i in range(Cout * Cin * Kh * Kw)]

y_dir = co.direct_conv2d_nchw(x, w, N, Cin, H, W, Cout, Kh, Kw, pad, stride, dilation)
y_im2col, col_elems = co.im2col_explicit_gemm(x, w, N, Cin, H, W, Cout, Kh, Kw, pad, stride, dilation)
err_im2col = max(abs(a - b) for a, b in zip(y_dir, y_im2col))
Hout = co.conv_out_size(H, Kh, pad, stride, dilation)
Wout = co.conv_out_size(W, Kw, pad, stride, dilation)
report(
    "direct_vs_explicit_im2col",
    Hout == 6 and Wout == 7 and col_elems == (Cin * Kh * Kw) * (N * Hout * Wout) and err_im2col < 1e-12,
    f"Hout={Hout} Wout={Wout} col_elems={col_elems} max_err={err_im2col:.2e}",
)

# 2. 非整除边界下的隐式 GEMM 片上坐标换算核函数（BM=4, BN=16, BK=8）
BM, BN, BK = 4, 16, 8
Ng = N * Hout * Wout
y_imp = [-999.0] * len(y_dir)
for pm in range(math.ceil(Cout / BM)):
    for pn in range(math.ceil(Ng / BN)):
        co.implicit_gemm_conv2d_tile(
            x, w, y_imp, N, Cin, H, W, Cout, Kh, Kw, pad, stride, dilation, pm, pn, BM, BN, BK
        )
err_imp = max(abs(a - b) for a, b in zip(y_dir, y_imp))
report("implicit_gemm_tiled", err_imp < 1e-12, f"Ng={Ng} max_err={err_imp:.2e}")

# 3. 二维 Winograd F(2x2, 3x3) 整除尺寸（8x8）乘法缩减 2.25 倍（4/9）与奇数尺寸（7x9）精度核验
N_w, Cin_w, H_w, W_w, Cout_w = 2, 4, 8, 8, 6
xw = [((i * 5 + 2) % 13 - 6) * 0.25 for i in range(N_w * Cin_w * H_w * W_w)]
ww = [((i * 9 + 1) % 11 - 5) * 0.5 for i in range(Cout_w * Cin_w * 9)]
y_ref_even = co.direct_conv2d_nchw(xw, ww, N_w, Cin_w, H_w, W_w, Cout_w, 3, 3, pad=1, stride=1, dilation=1)
y_wino_even, wino_muls = co.winograd_conv2d_f2x2_3x3(xw, ww, N_w, Cin_w, H_w, W_w, Cout_w, pad=1)
direct_muls = N_w * Cout_w * H_w * W_w * Cin_w * 9
err_wino_even = max(abs(a - b) for a, b in zip(y_ref_even, y_wino_even))

# 奇数空间尺寸（7x9）边界裁剪验证
H_odd, W_odd = 7, 9
xw_odd = [((i * 3 + 7) % 15 - 7) * 0.125 for i in range(N_w * Cin_w * H_odd * W_odd)]
y_ref_odd = co.direct_conv2d_nchw(xw_odd, ww, N_w, Cin_w, H_odd, W_odd, Cout_w, 3, 3, pad=1, stride=1)
y_wino_odd, _ = co.winograd_conv2d_f2x2_3x3(xw_odd, ww, N_w, Cin_w, H_odd, W_odd, Cout_w, pad=1)
err_wino_odd = max(abs(a - b) for a, b in zip(y_ref_odd, y_wino_odd))
report(
    "winograd_f2x2_3x3",
    direct_muls * 4 == wino_muls * 9 and err_wino_even < 1e-12 and err_wino_odd < 1e-12,
    f"direct_muls={direct_muls} wino_muls={wino_muls} ratio={direct_muls/wino_muls:.2f}x err_odd={err_wino_odd:.2e}",
)

# 4. 端侧零拷贝间接卷积（指针表体积缩小 Cin 倍，且原地刷新输入像素无需重建指针表）
Cin_e, Cout_e, He, We = 16, 8, 9, 10
xe_nchw = [((i * 13 + 1) % 23 - 11) * 0.125 for i in range(1 * Cin_e * He * We)]
we_oihw = [((i * 7 + 4) % 19 - 9) * 0.25 for i in range(Cout_e * Cin_e * 9)]
xe_nhwc = nchw_to_nhwc(xe_nchw, 1, Cin_e, He, We)
we_ohwi = oihw_to_ohwi(we_oihw, Cout_e, Cin_e, 3, 3)
zero_vec = [0.0] * Cin_e

table = co.build_indirection_table(xe_nhwc, zero_vec, 1, He, We, Cin_e, 3, 3, pad=1, stride=2, dilation=2)
He_out = co.conv_out_size(He, 3, pad=1, stride=2, dilation=2)
We_out = co.conv_out_size(We, 3, pad=1, stride=2, dilation=2)
_, explicit_elems = co.im2col_explicit_gemm(xe_nchw, we_oihw, 1, Cin_e, He, We, Cout_e, 3, 3, pad=1, stride=2, dilation=2)
ye_ind = co.indirect_conv2d_nhwc(we_ohwi, table, 1, He_out, We_out, Cin_e, Cout_e, 3, 3)
ye_ref_nhwc = nchw_to_nhwc(
    co.direct_conv2d_nchw(xe_nchw, we_oihw, 1, Cin_e, He, We, Cout_e, 3, 3, pad=1, stride=2, dilation=2),
    1, Cout_e, He_out, We_out,
)
err_ind1 = max(abs(a - b) for a, b in zip(ye_ind, ye_ref_nhwc))

# 模拟下一帧推理原地更新 xe_nhwc 数据而不重建指针表 table
for idx in range(len(xe_nchw)):
    xe_nchw[idx] = ((idx * 3 + 5) % 17 - 8) * 0.5
xe_nhwc[:] = nchw_to_nhwc(xe_nchw, 1, Cin_e, He, We)
ye_ind2 = co.indirect_conv2d_nhwc(we_ohwi, table, 1, He_out, We_out, Cin_e, Cout_e, 3, 3)
ye_ref2_nhwc = nchw_to_nhwc(
    co.direct_conv2d_nchw(xe_nchw, we_oihw, 1, Cin_e, He, We, Cout_e, 3, 3, pad=1, stride=2, dilation=2),
    1, Cout_e, He_out, We_out,
)
err_ind2 = max(abs(a - b) for a, b in zip(ye_ind2, ye_ref2_nhwc))
report(
    "zero_copy_indirect_conv",
    explicit_elems == len(table) * Cin_e and err_ind1 < 1e-12 and err_ind2 < 1e-12,
    f"table_len={len(table)} shrink={explicit_elems // len(table)}x err_reuse={err_ind2:.2e}",
)

# 5. 低比特 int8/uint8 零点偏移离线权重行和抵消微内核（对称权重 zw=0 与完全非对称 zw!=0 逐比特核验）
K_q = 36
qx_u8 = [(i * 19 + 37) % 256 for i in range(K_q)]
qw_i8 = [((i * 23 + 11) % 255) - 127 for i in range(K_q)]
zx, zw_asym, orig_bias = 128, -5, 420

eff_bias_sym = co.precompute_quant_bias_i32(qw_i8, zx=zx, zw=0, orig_bias_i32=orig_bias)
acc_fast_sym = co.quantized_dot_int8_microkernel(qx_u8, qw_i8, eff_bias_sym, zw=0)
acc_ref_sym = sum((qx - zx) * qw for qx, qw in zip(qx_u8, qw_i8)) + orig_bias

eff_bias_asym = co.precompute_quant_bias_i32(qw_i8, zx=zx, zw=zw_asym, orig_bias_i32=orig_bias)
acc_fast_asym = co.quantized_dot_int8_microkernel(qx_u8, qw_i8, eff_bias_asym, zw=zw_asym)
acc_ref_asym = sum((qx - zx) * (qw - zw_asym) for qx, qw in zip(qx_u8, qw_i8)) + orig_bias

report(
    "quantized_int8_zero_point_cancel",
    acc_fast_sym == acc_ref_sym and acc_fast_asym == acc_ref_asym,
    f"sym={acc_fast_sym} asym={acc_fast_asym}",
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
