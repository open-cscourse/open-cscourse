#include <stddef.h>

int clamp_and_scale(int x, int factor);

long transform_sum(const int *buf, size_t len) {
    long acc = 0;
    for (size_t i = 0; i < len; i++) {
        acc += clamp_and_scale(buf[i], 8);
    }
    return acc;
}

int main(void) {
    static int sample[4] = {-5, 12, 100, 300};
    return transform_sum(sample, 4) == (0 + 96 + 800 + 2040) ? 0 : 1;
}
