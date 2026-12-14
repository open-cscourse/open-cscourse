// 第 5 步：协程与通道。运行 go run v5.go，或 go build -o v5 v5.go 之后运行 v5。
// 同一个积分：把样本切成几段，每段交给一个协程，部分和经由通道汇总。
// 协程由 Go 运行时在几条工作线程上调度，创建一个协程不进内核。
package main

import (
	"fmt"
	"math"
	"runtime"
	"sync"
	"time"
)

const (
	lgn    = 22
	ns     = 1 << lgn
	terms  = 16
	rounds = 7
	li2    = 0.5822405264650125
)

// 与 C 版逐字对应的按元素的函数
func horner(x float64) float64 {
	v := 1.0 / terms
	for k := terms - 1; k >= 1; k-- {
		v = v*x + 1.0/float64(k)
	}
	return v
}

func block(a []float64) float64 {
	s := 0.0
	for _, x := range a {
		s += horner(x)
	}
	return s
}

// 把样本切成 nb 段，每段开一个协程，部分和从通道里收回来再相加
func sumGo(a []float64, nb int) float64 {
	ch := make(chan float64, nb)
	for j := 0; j < nb; j++ {
		lo, hi := len(a)/nb*j, len(a)/nb*(j+1)
		go func(seg []float64) { ch <- block(seg) }(a[lo:hi])
	}
	s := 0.0
	for j := 0; j < nb; j++ {
		s += <-ch // 通道的接收既是取数据，也是等那个协程算完
	}
	return s
}

func main() {
	a := make([]float64, ns)
	h := 0.5 / ns
	for i := range a {
		a[i] = (float64(i) + 0.5) * h
	}

	best := make([]float64, 5)
	val := make([]float64, 5)
	serial := math.Inf(1)
	for r := 0; r < rounds; r++ {
		t := time.Now()
		v := block(a)
		if d := time.Since(t).Seconds(); d < serial {
			serial, val[0] = d, v
		}
		for p := 1; p <= 4; p++ {
			if r == 0 {
				best[p] = math.Inf(1)
			}
			runtime.GOMAXPROCS(p)
			t = time.Now()
			v = sumGo(a, 64)
			if d := time.Since(t).Seconds(); d < best[p] {
				best[p], val[p] = d, v
			}
		}
	}
	runtime.GOMAXPROCS(4)
	fmt.Printf("mode=serial wall=%.5f val=%.14f err=%.3e\n", serial, val[0]*h, val[0]*h-li2)
	for p := 1; p <= 4; p++ {
		fmt.Printf("p=%d wall=%.5f speedup=%.2f val=%.14f\n", p, best[p], serial/best[p], val[p]*h)
	}

	// 创建并汇合一个协程要多少时间：开 n 个什么也不做的协程，用等待组汇合
	const n = 200000
	spawn := math.Inf(1)
	for r := 0; r < rounds; r++ {
		var wg sync.WaitGroup
		t := time.Now()
		wg.Add(n)
		for i := 0; i < n; i++ {
			go func() { wg.Done() }()
		}
		wg.Wait()
		if d := time.Since(t).Seconds() / n; d < spawn {
			spawn = d
		}
	}
	fmt.Printf("spawn_us=%.3f n=%d\n", spawn*1e6, n)
}
