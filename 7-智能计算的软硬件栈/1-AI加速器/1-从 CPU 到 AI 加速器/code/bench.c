#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

/* 统一微切片参数：M=64, K=128, N=128，半精度每元素占 2 字节 */
#define M_SIM 64
#define K_SIM 128
#define N_SIM 128
#define ELEM_B 2

static float X_mat[M_SIM][K_SIM];
static float W_mat[K_SIM][N_SIM];
static float Y_ref[M_SIM][N_SIM];
static float Y_out[M_SIM][N_SIM];

typedef struct {
  long long macs, inst_mac, inst_mem, inst_ctrl;
  long long cyc_mac, cyc_mem, cyc_ctrl;
  long long offchip_bytes, op_reads;
} Stats;

#define C_LINE 64
#define C_WAYS 4
#define C_SETS 128
typedef struct { uint32_t tag; uint64_t used; int valid, dirty; } CLine;
static CLine l1[C_SETS][C_WAYS];
static uint64_t l1_tick;
static long long l1_hits, l1_misses;

static void l1_reset(void) {
  memset(l1, 0, sizeof(l1));
  l1_tick = 0;
  l1_hits = l1_misses = 0;
}

static int l1_access(uint32_t addr, int is_write, int ideal_mem, Stats *st) {
  uint32_t blk = addr / C_LINE, set = blk % C_SETS, tag = blk / C_SETS;
  l1_tick++;
  CLine *vic = &l1[set][0];
  for (int w = 0; w < C_WAYS; w++) {
    CLine *l = &l1[set][w];
    if (l->valid && l->tag == tag) {
      l1_hits++;
      l->used = l1_tick;
      if (is_write) l->dirty = 1;
      return ideal_mem ? 0 : 4;
    }
    if (l->used < vic->used) vic = l;
  }
  l1_misses++;
  if (vic->valid && vic->dirty) st->offchip_bytes += C_LINE;
  st->offchip_bytes += C_LINE;
  vic->valid = 1;
  vic->dirty = is_write;
  vic->tag = tag;
  vic->used = l1_tick;
  return ideal_mem ? 0 : (4 + 100);
}

static void l1_flush(Stats *st) {
  for (int s = 0; s < C_SETS; s++)
    for (int w = 0; w < C_WAYS; w++)
      if (l1[s][w].valid && l1[s][w].dirty) {
        st->offchip_bytes += C_LINE;
        l1[s][w].dirty = 0;
      }
}

static uint32_t addr_X(int m, int k) { return (uint32_t)((m * K_SIM + k) * ELEM_B); }
static uint32_t addr_W(int k, int n) { return 0x100000u + (uint32_t)((n * K_SIM + k) * ELEM_B); }
static uint32_t addr_Y(int m, int n) { return 0x200000u + (uint32_t)((m * N_SIM + n) * ELEM_B); }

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

static Stats run_scalar(int use_l1, int ideal_mem) {
  Stats st = {0};
  l1_reset();
  memset(Y_out, 0, sizeof(Y_out));
  for (int m = 0; m < M_SIM; m++) {
    for (int n = 0; n < N_SIM; n++) {
      float acc = 0.0f;
      for (int k = 0; k < K_SIM; k++) {
        st.inst_mem += 2;
        if (use_l1) {
          st.cyc_mem += 1 + l1_access(addr_X(m, k), 0, ideal_mem, &st);
          st.cyc_mem += 1 + l1_access(addr_W(k, n), 0, ideal_mem, &st);
        } else {
          st.cyc_mem += 2 * (1 + 100);
          st.offchip_bytes += 2 * ELEM_B;
        }
        st.op_reads += 2;
        acc += X_mat[m][k] * W_mat[k][n];
        st.inst_mac++;
        st.cyc_mac++;
        st.macs++;
        st.inst_ctrl += 4;
        st.cyc_ctrl += 4;
      }
      Y_out[m][n] = acc;
      st.inst_mem++;
      if (use_l1) st.cyc_mem += 1 + l1_access(addr_Y(m, n), 1, ideal_mem, &st);
      else { st.cyc_mem += 1 + 100; st.offchip_bytes += ELEM_B; }
      st.inst_ctrl += 4;
      st.cyc_ctrl += 4;
    }
  }
  if (use_l1) l1_flush(&st);
  return st;
}

static Stats run_vector16(void) {
  Stats st = {0};
  memset(Y_out, 0, sizeof(Y_out));
  const int V = 16;
  for (int m = 0; m < M_SIM; m++) {
    for (int n = 0; n < N_SIM; n++) {
      float acc = 0.0f;
      for (int k = 0; k < K_SIM; k += V) {
        st.inst_mem += 2;
        st.cyc_mem += 2;
        st.op_reads += 2 * V;
        for (int i = 0; i < V; i++) acc += X_mat[m][k + i] * W_mat[k + i][n];
        st.inst_mac++;
        st.cyc_mac++;
        st.macs += V;
        st.inst_ctrl += 4;
        st.cyc_ctrl += 4;
      }
      Y_out[m][n] = acc;
      st.inst_mem++;
      st.cyc_mem++;
      st.inst_ctrl += 4;
      st.cyc_ctrl += 4;
    }
  }
  return st;
}

static Stats run_matrix16(void) {
  Stats st = {0};
  memset(Y_out, 0, sizeof(Y_out));
  const int S = 16, TM = 32, TN = 32, TK = 32;
  for (int m0 = 0; m0 < M_SIM; m0 += TM) {
    for (int n0 = 0; n0 < N_SIM; n0 += TN) {
      for (int k0 = 0; k0 < K_SIM; k0 += TK) {
        st.offchip_bytes += (long long)(TM * TK + TK * TN) * ELEM_B;
        st.inst_mem += 2;
        st.cyc_mem += 2;
        for (int ks = 0; ks < TK; ks += S) {
          for (int ns = 0; ns < TN; ns += S) {
            st.op_reads += S * S + TM * S;
            st.inst_mac++;
            st.cyc_mac += TM;
            st.inst_ctrl += 4;
            st.cyc_ctrl += 4;
            for (int m = m0; m < m0 + TM; m++)
              for (int k = k0 + ks; k < k0 + ks + S; k++)
                for (int n = n0 + ns; n < n0 + ns + S; n++) {
                  Y_out[m][n] += X_mat[m][k] * W_mat[k][n];
                  st.macs++;
                }
          }
        }
      }
      st.offchip_bytes += (long long)(TM * TN) * ELEM_B;
      st.inst_mem++;
      st.cyc_mem++;
    }
  }
  return st;
}

static void emit(const char *tag, Stats st, int peak) {
  long long cyc = st.cyc_mac + st.cyc_mem + st.cyc_ctrl;
  long long inst = st.inst_mac + st.inst_mem + st.inst_ctrl;
  double mac_cyc = (double)st.macs / (double)cyc;
  double util = 100.0 * mac_cyc / peak;
  double ai = st.offchip_bytes > 0 ? (2.0 * (double)st.macs) / (double)st.offchip_bytes : 0.0;
  printf("%s ok=%d inst=%lld cyc=%lld cyc_per_mac=%.2f mac_per_cyc=%.2f util=%.1f op_rd=%.3f offB=%lld ai=%.2f\n",
         tag, verify_out(), inst, cyc, (double)cyc / (double)st.macs, mac_cyc, util,
         (double)st.op_reads / (double)st.macs, st.offchip_bytes, ai);
}

static void emit_roofline(void) {
  const double K = 4096.0, N = 4096.0;
  const int Ms[] = {1, 16, 64, 256, 2048};
  const double r_a100 = 312e3 / 1555.0;
  const double r_910 = 256e3 / 1200.0;
  const double r_tpu = 275e3 / 1200.0;
  printf("ridge a100=%.1f ascend910=%.1f tpuv4=%.1f\n", r_a100, r_910, r_tpu);
  for (int i = 0; i < 5; i++) {
    double M = Ms[i];
    double ai = (2.0 * M * K * N) / (2.0 * (M * K + K * N + M * N));
    printf("llm M=%d ai=%.2f a100=%.2f ascend910=%.2f tpuv4=%.2f\n",
           Ms[i], ai,
           100.0 * fmin(1.0, ai / r_a100),
           100.0 * fmin(1.0, ai / r_910),
           100.0 * fmin(1.0, ai / r_tpu));
  }
  const int Ts[] = {32, 64, 128, 256, 512};
  for (int i = 0; i < 5; i++) {
    double T = Ts[i];
    double ai = (2.0 * T * T * K) / (2.0 * (2.0 * T * K + T * T));
    printf("tile T=%d sram_kib=%.1f ai=%.2f\n", Ts[i], (T * T * 4.0) / 1024.0, ai);
  }
}

int main(void) {
  init_data();
  emit("scalar_nocache", run_scalar(0, 0), 1);
  Stats l1_st = run_scalar(1, 0);
  emit("scalar_l1", l1_st, 1);
  printf("l1_hit_rate=%.2f\n", 100.0 * l1_hits / (l1_hits + l1_misses));
  emit("scalar_ideal", run_scalar(1, 1), 1);
  emit("vector16", run_vector16(), 16);
  emit("matrix16", run_matrix16(), 256);
  emit_roofline();
  return 0;
}
