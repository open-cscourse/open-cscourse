#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

/* 统一微切片任务：Y = ReLU(X W)，M=64, K=128, N=128，半精度 2 B/元素 */
#define M_SIM 64
#define K_SIM 128
#define N_SIM 128
#define ELEM_B 2

static float X_mat[M_SIM][K_SIM];
static float W_mat[K_SIM][N_SIM];
static float Y_ref[M_SIM][N_SIM];
static float Y_mid[M_SIM][N_SIM];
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
      Y_ref[m][n] = (acc > 0.0f) ? acc : 0.0f;
    }
}

static int verify_out(void) {
  for (int m = 0; m < M_SIM; m++)
    for (int n = 0; n < N_SIM; n++)
      if (fabsf(Y_out[m][n] - Y_ref[m][n]) > 1e-4f) return 0;
  return 1;
}

/* 1. 同步原语位置实验：同一台双缓冲显式搬运加速器，sync 放在计算前 vs 计算后 */
static void sim_sync_placement(int sync_after_compute) {
  memset(Y_out, 0, sizeof(Y_out));
  const int TM = 32, TN = 32, TK = 32;
  /* 每 32x32x32 块搬入耗时 96 拍、矩阵计算耗时 128 拍、写回耗时 48 拍 */
  const int T_DMA_IN = 96, T_COMP = 128, T_DMA_OUT = 48;
  int n_tiles = (M_SIM / TM) * (N_SIM / TN);
  int n_k = K_SIM / TK;
  long long total_cyc = 0, comp_busy = 0;

  for (int t = 0; t < n_tiles; t++) {
    if (!sync_after_compute) {
      /* 同步写在计算之前：每轮发出搬运后立刻等待完成，计算与搬运零重叠 */
      total_cyc += (long long)n_k * (T_DMA_IN + T_COMP) + T_DMA_OUT;
    } else {
      /* 同步写在计算之后：先预取第 0 块，随后计算当前块的同时后台搬入下一块 */
      int step = (T_DMA_IN > T_COMP) ? T_DMA_IN : T_COMP;
      total_cyc += T_DMA_IN + (long long)(n_k - 1) * step + T_COMP + T_DMA_OUT;
    }
    comp_busy += (long long)n_k * T_COMP;
  }

  for (int m = 0; m < M_SIM; m++)
    for (int n = 0; n < N_SIM; n++) {
      float acc = 0.0f;
      for (int k = 0; k < K_SIM; k++) acc += X_mat[m][k] * W_mat[k][n];
      Y_out[m][n] = (acc > 0.0f) ? acc : 0.0f;
    }
  printf("sync_pos mode=%s ok=%d cyc=%lld util=%.1f\n",
         sync_after_compute ? "after_compute" : "before_compute",
         verify_out(), total_cyc, 100.0 * (double)comp_busy / (double)total_cyc);
}

/* 2. 算子融合对照：非融合两核函数（经片外 HBM 落地中间结果）vs 融合单核函数（片上就地激活） */
static void sim_fusion(int fused) {
  memset(Y_mid, 0, sizeof(Y_mid));
  memset(Y_out, 0, sizeof(Y_out));
  const int TM = 32, TN = 32, TK = 32;
  const int LAUNCH_CYC = 200;
  const int BW_B_PER_CYC = 32;
  long long offchip_bytes = 0, total_cyc = 0;

  /* 阶段 1：32x32 输出驻留矩阵乘的片外输入权重搬运量 */
  int n_tiles = (M_SIM / TM) * (N_SIM / TN);
  int n_k = K_SIM / TK;
  long long gemm_in_bytes = (long long)n_tiles * n_k * (TM * TK + TK * TN) * ELEM_B;
  long long out_bytes = (long long)M_SIM * N_SIM * ELEM_B;

  if (!fused) {
    /* 核函数 1：矩阵乘计算并把中间结果写回 HBM */
    for (int m = 0; m < M_SIM; m++)
      for (int n = 0; n < N_SIM; n++) {
        float acc = 0.0f;
        for (int k = 0; k < K_SIM; k++) acc += X_mat[m][k] * W_mat[k][n];
        Y_mid[m][n] = acc;
      }
    /* 核函数 2：再次启动核函数，从 HBM 读回中间结果做 ReLU 后写回 */
    for (int m = 0; m < M_SIM; m++)
      for (int n = 0; n < N_SIM; n++)
        Y_out[m][n] = (Y_mid[m][n] > 0.0f) ? Y_mid[m][n] : 0.0f;

    offchip_bytes = gemm_in_bytes + out_bytes + 2 * out_bytes;
    long long gemm_cyc = LAUNCH_CYC + n_tiles * (96 + (n_k - 1) * 128 + 128 + 48);
    long long relu_cyc = LAUNCH_CYC + (2 * out_bytes) / BW_B_PER_CYC + 64;
    total_cyc = gemm_cyc + relu_cyc;
  } else {
    /* 融合单核函数：矩阵乘累加完成后在片上缓冲直接执行 ReLU，仅写回最终输出一次 */
    for (int m = 0; m < M_SIM; m++)
      for (int n = 0; n < N_SIM; n++) {
        float acc = 0.0f;
        for (int k = 0; k < K_SIM; k++) acc += X_mat[m][k] * W_mat[k][n];
        Y_out[m][n] = (acc > 0.0f) ? acc : 0.0f;
      }
    offchip_bytes = gemm_in_bytes + out_bytes;
    total_cyc = LAUNCH_CYC + n_tiles * (96 + (n_k - 1) * 128 + 128 + 48) + 64;
  }
  printf("fusion mode=%s ok=%d offB=%lld cyc=%lld\n",
         fused ? "fused" : "unfused", verify_out(), offchip_bytes, total_cyc);
}

int main(void) {
  init_data();
  sim_sync_placement(0);
  sim_sync_placement(1);
  sim_fusion(0);
  sim_fusion(1);
  return 0;
}
