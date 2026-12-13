// Go：谁上栈、谁上堆。编译器做逃逸分析，证明不了一个变量活不过本次调用就只好把它
// 放到堆上，由垃圾回收负责。运行：go run esc.go；看判断过程：go build -gcflags=-m esc.go
package main

import (
	"fmt"
	"runtime"
)

//go:noinline
func stays(n int) int { // 局部数组用完就扔，编译器把它留在栈帧上
	var a [8]int
	for i := range a {
		a[i] = n + i
	}
	return a[n%8]
}

//go:noinline
func escapes(n int) *int { // 取了地址又返回出去，这个变量只能放到堆上
	v := n * 2
	return &v
}

func allocs(f func(int)) uint64 { // 跑一百万次，数这中间堆上多出了几个对象
	var a, b runtime.MemStats
	runtime.GC()
	runtime.ReadMemStats(&a)
	for i := 0; i < 1000000; i++ {
		f(i)
	}
	runtime.ReadMemStats(&b)
	return b.Mallocs - a.Mallocs
}

func main() {
	var sink int
	var psink *int
	n1 := allocs(func(i int) { sink = stays(i) })
	n2 := allocs(func(i int) { psink = escapes(i) })
	var m runtime.MemStats
	runtime.ReadMemStats(&m)
	fmt.Printf("esc stays=%d escapes=%d gc_cycles=%d sink=%d psink=%d\n",
		n1, n2, m.NumGC, sink, *psink)
}
