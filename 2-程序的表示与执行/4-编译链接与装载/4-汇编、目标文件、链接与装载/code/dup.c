/* 同一个全局符号的几种定义方式，靠宏切换：WEAK 把它变成弱符号，VALUE 是它的初值。
   不带 VALUE 编译时写成试探性定义，看它在 -fcommon 与 -fno-common 下的不同待遇。 */
#ifdef WEAK
__attribute__((weak))
#endif
#ifdef VALUE
int g = VALUE;
#else
int g;
#endif
