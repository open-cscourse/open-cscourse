#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

/* 统一微切片参数：M=64, K=128, N=128，与 7.1.1—7.1.3 保持一致 */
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

static int verify_out(int apply_relu) {
  for (int m = 0; m < M_SIM; m++)
    for (int n = 0; n < N_SIM; n++) {
      float want = (apply_relu && Y_ref[m][n] < 0.0f) ? 0.0f : Y_ref[m][n];
      if (fabsf(Y_out[m][n] - want) > 1e-4f) return 0;
    }
  return 1;
}

/* 1. 对比二维 16x16 脉动阵列（时间归约）与三维 16x16x16 Cube（空间归约） */
static void sim_2d_vs_3d_cube(void) {
  const int S = 16;
  /* 二维 16x16 脉动阵列：每块 16x16 权重流过 M_SIM=64 行，带 2*16-2=30 拍填充排空 */
  memset(Y_out, 0, sizeof(Y_out));
  long long cyc_2d = 0, macs_2d = 0;
  for (int k0 = 0; k0 < K_SIM; k0 += S)
    for (int n0 = 0; n0 < N_SIM; n0 += S) {
      cyc_2d += M_SIM + 2 * S - 2;
      for (int m = 0; m < M_SIM; m++)
        for (int k = k0; k < k0 + S; k++)
          for (int n = n0; n < n0 + S; n++) {
            Y_out[m][n] += X_mat[m][k] * W_mat[k][n];
            macs_2d++;
          }
    }
  printf("array_2d ok=%d cyc=%lld mac_per_cyc=%.1f util=%.1f in_bits_per_cyc=%d\n",
         verify_out(0), cyc_2d, (double)macs_2d / (double)cyc_2d,
         100.0 * (double)macs_2d / ((double)cyc_2d * 256.0), S * 16);

  /* 三维 16x16x16 Cube：每拍直接完成两个 16x16 FP16 矩阵块相乘（4096 次乘加，零填充排空） */
  memset(Y_out, 0, sizeof(Y_out));
  long long cyc_3d = 0, macs_3d = 0;
  for (int m0 = 0; m0 < M_SIM; m0 += S)
    for (int n0 = 0; n0 < N_SIM; n0 += S)
      for (int k0 = 0; k0 < K_SIM; k0 += S) {
        cyc_3d += 1;
        for (int m = m0; m < m0 + S; m++)
          for (int k = k0; k < k0 + S; k++)
            for (int n = n0; n < n0 + S; n++) {
              Y_out[m][n] += X_mat[m][k] * W_mat[k][n];
              macs_3d++;
            }
      }
  printf("cube_3d ok=%d cyc=%lld mac_per_cyc=%.1f util=%.1f in_bits_per_cyc=%d\n",
         verify_out(0), cyc_3d, (double)macs_3d / (double)cyc_3d,
         100.0 * (double)macs_3d / ((double)cyc_3d * 4096.0), S * S * 16);
}

/* 2. 昇腾 910 算力、L0C 累加器容量与 910A/910B 矩向配比校验 */
static void sim_ascend_specs(void) {
  double tflops_910 = 32.0 * 4096.0 * 2.0 * 0.977e9 / 1e12;
  int l0c_kb = 256;
  int block_kb = (16 * 16 * 4) / 1024;
  int l0c_blocks = l0c_kb / block_kb;
  int max_tile_side = (int)sqrt((double)l0c_blocks * 16.0 * 16.0);
  printf("ascend910 tflops=%.1f l0c_blocks=%d max_tile=%d\n",
         tflops_910, l0c_blocks, max_tile_side);
}

/* 3. 三队列（MTE / Cube / Vector）串行等待与软件事件同步异步流水对照（Y = ReLU(X W)） */
static void sim_three_queues(int use_event_pipe) {
  memset(Y_out, 0, sizeof(Y_out));
  const int TM = 32, TN = 32, TK = 32;
  /* 每 32x32x32 块：MTE 搬入耗时 48 拍，Cube 需 8 拍（8 个 16^3 块），
     若片上复用扩至 4 次子块或带宽受限时令 Cube 占 32 拍、MTE_in 占 32 拍；
     每输出块结尾 Vector 执行 ReLU 占 16 拍、MTE_out 写回占 24 拍。 */
  const int T_MTE_IN = 32, T_CUBE = 32, T_VEC = 16, T_MTE_OUT = 24;
  long long total_cyc = 0, cube_busy = 0;

  int n_out_tiles = (M_SIM / TM) * (N_SIM / TN);
  int n_k_steps = K_SIM / TK;
  if (!use_event_pipe) {
    /* 串行模式：所有队列两两阻塞，每次搬入、计算、激活、写回顺序排队 */
    total_cyc = (long long)n_out_tiles * ((long long)n_k_steps * (T_MTE_IN + T_CUBE) + T_VEC + T_MTE_OUT);
  } else {
    /* 事件同步多队列流水：首块预取后，MTE_in、Cube、Vector 与 MTE_out 三队列并行重叠 */
    long long mte_t = 0, cube_t = 0, vec_t = 0, out_t = 0;
    for (int t = 0; t < n_out_tiles; t++) {
      for (int k = 0; k < n_k_steps; k++) {
        mte_t += T_MTE_IN;
        long long c_start = (cube_t > mte_t) ? cube_t : mte_t;
        cube_t = c_start + T_CUBE;
      }
      long long v_start = (vec_t > cube_t) ? vec_t : cube_t;
      vec_t = v_start + T_VEC;
      long long o_start = (out_t > vec_t) ? out_t : vec_t;
      out_t = o_start + T_MTE_OUT;
    }
    total_cyc = out_t;
  }

  for (int m = 0; m < M_SIM; m++)
    for (int n = 0; n < N_SIM; n++) {
      float acc = 0.0f;
      for (int k = 0; k < K_SIM; k++) acc += X_mat[m][k] * W_mat[k][n];
      Y_out[m][n] = (acc > 0.0f) ? acc : 0.0f;
    }
  cube_busy = (long long)n_out_tiles * n_k_steps * T_CUBE;
  printf("queues mode=%s ok=%d cyc=%lld cube_busy=%lld cube_util=%.1f\n",
         use_event_pipe ? "event_async" : "serial",
         verify_out(1), total_cyc, cube_busy, 100.0 * (double)cube_busy / (double)total_cyc);
}

int main(void) {
  init_data();
  sim_2d_vs_3d_cube();
  sim_ascend_specs();
  sim_three_queues(0);
  sim_three_queues(1);
  return 0;
}
