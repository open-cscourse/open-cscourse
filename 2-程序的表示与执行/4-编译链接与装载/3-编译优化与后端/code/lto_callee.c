int clamp_and_scale(int x, int factor) {
    int clamped = x < 0 ? 0 : (x > 255 ? 255 : x);
    return clamped * factor;
}
