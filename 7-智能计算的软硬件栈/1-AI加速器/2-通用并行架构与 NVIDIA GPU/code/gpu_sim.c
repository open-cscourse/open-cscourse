#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

/* 统一微切片参数：M=64, K=128, N=128，与 7.1.1 保持一致 */
#define M_SIM 64
#define K_SIM 128
#define N_SIM 128
#define WARP 32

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

/* 1. 线程束延迟隐藏模型：每个线程束每轮发 1 次长延迟访存（L=200 拍）后做 C=20 拍计算 */
static void sim_warp_hiding(void) {
  const int L = 200, C = 20, ITERS = 64;
  const int W_list[] = {1, 2, 4, 8, 12, 16};
  for (int idx = 0; idx < 6; idx++) {
    int nw = W_list[idx];
    int ready[32] = {0}, step[32] = {0}, done = 0, rr = 0;
    long long cyc = 0, busy = 0;
    while (done < nw) {
      int pick = -1;
      for (int i = 0; i < nw; i++) {
        int w = (rr + i) % nw;
        if (step[w] < ITERS && ready[w] <= cyc) {
          pick = w;
          rr = (w + 1) % nw;
          break;
        }
      }
      if (pick >= 0) {
        /* 发射 1 拍计算，并在本轮结束后启动下一轮长延迟访存 */
        busy += C;
        cyc += C;
        step[pick]++;
        ready[pick] = (int)cyc + L;
        if (step[pick] == ITERS) done++;
      } else {
        int next_t = 1 << 30;
        for (int w = 0; w < nw; w++)
          if (step[w] < ITERS && ready[w] < next_t) next_t = ready[w];
        cyc = next_t;
      }
    }
    printf("warp_hide W=%d cyc=%lld util=%.1f\n", nw, cyc, 100.0 * (double)busy / (double)cyc);
  }
}

/* 2. SIMT 分支发散模型：32 通道线程束执行分段激活（快路径 4 拍、慢路径 12 拍、汇合尾 4 拍） */
static void sim_divergence(void) {
  const int NWARP = 64;
  for (int mode = 0; mode < 2; mode++) {
    long long total_cyc = 0, useful_lanes = 0, total_lanes = 0;
    for (int w = 0; w < NWARP; w++) {
      uint32_t mask_a = 0, mask_b = 0;
      for (int lane = 0; lane < WARP; lane++) {
        int cond = (mode == 0) ? (w % 2 == 0) : (lane % 2 == 0);
        if (cond) mask_a |= (1u << lane);
        else      mask_b |= (1u << lane);
      }
      if (mask_a) {
        total_cyc += 4;
        useful_lanes += 4 * __builtin_popcount(mask_a);
        total_lanes += 4 * WARP;
      }
      if (mask_b) {
        total_cyc += 12;
        useful_lanes += 12 * __builtin_popcount(mask_b);
        total_lanes += 12 * WARP;
      }
      total_cyc += 4;
      useful_lanes += 4 * WARP;
      total_lanes += 4 * WARP;
    }
    printf("div mode=%s cyc=%lld simd_util=%.1f\n",
           mode == 0 ? "warp_aligned" : "lane_divergent",
           total_cyc, 100.0 * (double)useful_lanes / (double)total_lanes);
  }
}

/* 3. 合并访存与共享内存 32 存储体冲突计数 */
static void sim_memory_access(void) {
  /* 32 线程各读 1 个 4 字节字，128 字节事务行 */
  const int strides[] = {1, 2, 4, 32};
  for (int i = 0; i < 4; i++) {
    int s = strides[i];
    int seen[1024] = {0}, txns = 0;
    for (int lane = 0; lane < WARP; lane++) {
      int addr_bytes = lane * s * 4;
      int line = addr_bytes / 128;
      if (!seen[line]) { seen[line] = 1; txns++; }
    }
    printf("coalesce stride=%d txns=%d eff=%.1f\n", s, txns, 100.0 / (double)txns);
  }
  /* 32 线程按列读取 32x32 矩阵（步长 32 vs 填充步长 33） */
  const int pads[] = {32, 33};
  for (int i = 0; i < 2; i++) {
    int ldm = pads[i];
    int cnt[32] = {0}, max_way = 0;
    for (int lane = 0; lane < WARP; lane++) {
      int bank = (lane * ldm) % 32;
      cnt[bank]++;
      if (cnt[bank] > max_way) max_way = cnt[bank];
    }
    printf("bank ldm=%d ways=%d\n", ldm, max_way);
  }
}

/* 4. 张量核心同步装载与双缓冲异步流水（TMA 抽象）在 64x128x128 矩阵乘上的实跑对照 */
static void sim_tc_pipeline(int async_double_buf) {
  memset(Y_out, 0, sizeof(Y_out));
  const int TM = 32, TN = 32, TK = 32;
  /* 每次搬运两块 32x32 BF16（共 4096 B），设每拍搬运 32 B，耗时 128 拍；
     每块 32x32x32 矩阵乘（32768 次乘加）在单 SM 1024 MAC/拍下耗时 32 拍，
     若片外带宽受限或分块扩大至 64x64x32（131072 MAC）耗时 128 拍。
     此处对 32x32x32 按每拍 256 MAC（单个 Ampere 张量核心）计，计算耗时 128 拍，与搬运 128 拍匹配。 */
  const int T_LOAD = 128;
  const int T_COMP = 128;
  const int T_STORE = 64;
  long long total_cyc = 0, tc_busy = 0;

  for (int m0 = 0; m0 < M_SIM; m0 += TM) {
    for (int n0 = 0; n0 < N_SIM; n0 += TN) {
      int ntiles = K_SIM / TK;
      if (!async_double_buf) {
        total_cyc += (long long)ntiles * (T_LOAD + T_COMP) + T_STORE;
      } else {
        /* 预取第 0 块（T_LOAD），中间各块搬运与计算重叠（max(T_LOAD, T_COMP)），末块计算加写回 */
        int step_cyc = (T_LOAD > T_COMP) ? T_LOAD : T_COMP;
        total_cyc += T_LOAD + (long long)(ntiles - 1) * step_cyc + T_COMP + T_STORE;
      }
      for (int k0 = 0; k0 < K_SIM; k0 += TK) {
        tc_busy += T_COMP;
        for (int m = m0; m < m0 + TM; m++)
          for (int n = n0; n < n0 + TN; n++) {
            float acc = Y_out[m][n];
            for (int k = k0; k < k0 + TK; k++) acc += X_mat[m][k] * W_mat[k][n];
            Y_out[m][n] = acc;
          }
      }
    }
  }
  printf("tc_pipe mode=%s ok=%d cyc=%lld tc_busy=%lld tc_util=%.1f\n",
         async_double_buf ? "async_2stage" : "sync",
         verify_out(), total_cyc, tc_busy, 100.0 * (double)tc_busy / (double)total_cyc);
}

int main(void) {
  init_data();
  sim_warp_hiding();
  sim_divergence();
  sim_memory_access();
  sim_tc_pipeline(0);
  sim_tc_pipeline(1);
  return 0;
}
