#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

/* 统一微切片参数：M=64, K=128, N=128，逐元素校验脉动阵列计算结果 */
#define M_SIM 64
#define K_SIM 128
#define N_SIM 128

static float X_mat[M_SIM][K_SIM];
static float W_mat[K_SIM][N_SIM];
static float Y_ref[M_SIM][N_SIM];
static float Y_out[M_SIM][N_SIM];

static void init_data(void) {
  for (int m = 0; m < M_SIM; m++)
    for (int k = 0; k < K_SIM; k++)
      X_mat[m][k] = (float)(((m * 7 + k * 3) % 11) - 5) * 0.25f;
  for (int k = 0; k < K_SIM; k++)
    for (int n = 0; n < N_SIM; n++)
      W_mat[k][n] = (float)(((k * 5 + n * 13) % 11) - 5) * 0.25f;
  for (int m = 0; m < M_SIM; m++)
    for (int n = 0; n < N_SIM; n++) {
      float acc = 0.0f;
      for (int k = 0; k < K_SIM; k++) acc += X_mat[m][k] * W_mat[k][n];
      Y_ref[m][n] = acc;
    }
}

static int verify_out(void) {
  for (int m = 0; m < M_SIM; m++)
    for (int n = 0; n < N_SIM; n++)
      if (fabsf(Y_out[m][n] - Y_ref[m][n]) > 1e-4f) return 0;
  return 1;
}

/* 1. 权重驻留脉动阵列执行模型：计算不同阵列边长 S 在 64x128x128 切片上的形状因子、流式因子与有效利用率 */
static void sim_systolic_slice(int S) {
  memset(Y_out, 0, sizeof(Y_out));
  long long total_cyc = 0;
  long long total_macs = 0;
  double shape_sum = 0.0, stream_sum = 0.0;
  int ops = 0;

  for (int k0 = 0; k0 < K_SIM; k0 += S) {
    int k_len = (k0 + S <= K_SIM) ? S : (K_SIM - k0);
    for (int n0 = 0; n0 < N_SIM; n0 += S) {
      int n_len = (n0 + S <= N_SIM) ? S : (N_SIM - n0);
      /* 脉动阵列需要 2*S - 2 拍填充与排空，加上 M_SIM 拍流式产出 */
      int cyc = M_SIM + 2 * S - 2;
      total_cyc += cyc;
      shape_sum += ((double)k_len * (double)n_len) / ((double)S * (double)S);
      stream_sum += (double)M_SIM / (double)cyc;
      ops++;
      for (int m = 0; m < M_SIM; m++)
        for (int k = k0; k < k0 + k_len; k++)
          for (int n = n0; n < n0 + n_len; n++) {
            Y_out[m][n] += X_mat[m][k] * W_mat[k][n];
            total_macs++;
          }
    }
  }
  double shape = 100.0 * shape_sum / ops;
  double stream = 100.0 * stream_sum / ops;
  double eff_util = 100.0 * (double)total_macs / ((double)total_cyc * S * S);
  printf("mxu_slice S=%d ok=%d cyc=%lld shape=%.1f stream=%.1f util=%.1f mac_per_cyc=%.1f\n",
         S, verify_out(), total_cyc, shape, stream, eff_util,
         (double)total_macs / (double)total_cyc);
}

/* 2. 对比大维度 LLM 预填充（M=2048, K=4096, N=4096）与窄投影（M=64, K=64, N=64）在 S=128 vs S=256 上的利用率 */
static void sim_shape_scaling(void) {
  typedef struct { const char *tag; int M, K, N; } Case;
  const Case cs[] = {
    {"narrow_64", 64, 64, 64},
    {"prefill_2048", 2048, 4096, 4096},
  };
  const int Ss[] = {128, 256};
  for (int c = 0; c < 2; c++) {
    for (int i = 0; i < 2; i++) {
      int S = Ss[i];
      int kt = (cs[c].K + S - 1) / S;
      int nt = (cs[c].N + S - 1) / S;
      double shape = ((double)cs[c].K * cs[c].N) / ((double)kt * S * nt * S);
      double stream = (double)cs[c].M / (double)(cs[c].M + 2 * S - 2);
      printf("scale case=%s S=%d shape=%.1f stream=%.1f util=%.1f\n",
             cs[c].tag, S, 100.0 * shape, 100.0 * stream, 100.0 * shape * stream);
    }
  }
}

/* 3. TPU v1 DDR3 (34 GB/s) 与 TPU v4 HBM (1200 GB/s) 的平衡点左移与静态流水停顿敏感度 */
static void sim_tpu_evolution(void) {
  /* TPU v1: 256x256 INT8 @ 700 MHz -> 91.75 TOPS, 34 GB/s DDR3, 1 B/elem */
  double v1_tops = 2.0 * 256.0 * 256.0 * 0.7e9 / 1e12;
  double v1_ridge_op = (v1_tops * 1e3) / 34.0;
  double v1_ridge_mac = v1_ridge_op / 2.0;
  /* 4 MiB 累加器容量验证：4096 行 x 256 列 x 4 字节 */
  int accum_mib = (4096 * 256 * 4) / (1024 * 1024);
  printf("tpu_v1 tops=%.1f ridge_op=%.0f ridge_mac=%.0f accum_mib=%d\n",
         v1_tops, v1_ridge_op, v1_ridge_mac, accum_mib);

  /* TPU v4: 275 TFLOP/s BF16, 1200 GB/s HBM, 2 B/elem */
  double v4_ridge_flop = 275e3 / 1200.0;
  double v4_ridge_mac = v4_ridge_flop / 2.0;
  printf("tpu_v4 ridge_flop=%.1f ridge_mac=%.1f shift_x=%.1f\n",
         v4_ridge_flop, v4_ridge_mac, v1_ridge_mac / v4_ridge_mac);

  /* 静态编译流水停顿传播模型：8 条粗粒度矩阵指令每条 256 拍，若第 3 条遭遇 200 拍权重缺口 */
  int n_inst = 8, base_cyc = n_inst * 256;
  int stall_cyc = base_cyc + 200;
  printf("static_pipe base=%d stall=%d slow_pct=%.1f\n",
         base_cyc, stall_cyc, 100.0 * (double)(stall_cyc - base_cyc) / (double)base_cyc);
}

int main(void) {
  init_data();
  sim_systolic_slice(16);
  sim_systolic_slice(64);
  sim_systolic_slice(128);
  sim_systolic_slice(256);
  sim_shape_scaling();
  sim_tpu_evolution();
  return 0;
}
