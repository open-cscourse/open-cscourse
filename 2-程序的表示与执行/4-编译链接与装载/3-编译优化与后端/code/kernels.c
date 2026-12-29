#include <stddef.h>
#include <stdint.h>

void twiddle_alias(int *xp, int *yp) {
    *xp += *yp;
    *xp += *yp;
}

void twiddle_restrict(int * restrict xp, const int * restrict yp) {
    *xp += *yp;
    *xp += *yp;
}

void wait_device_ready(volatile uint32_t *status_reg) {
    while ((*status_reg & 1u) == 0u) {
    }
}

void stencil_row(const int * restrict src, int * restrict dst,
                 int n, int row, int scale) {
    for (int col = 1; col < n - 1; col++) {
        int center = row * n + col;
        int up     = (row - 1) * n + col;
        int down   = (row + 1) * n + col;
        int weight = scale * 8;
        dst[center] = (src[up] + src[center] + src[down]) * weight;
    }
}

#pragma GCC push_options
#pragma GCC optimize ("-O2")
int stable_accum(const int *arr, int n) {
    int sum = 0;
    for (int i = 0; i < n; i++) {
        sum += arr[i];
    }
    return sum;
}
#pragma GCC pop_options

