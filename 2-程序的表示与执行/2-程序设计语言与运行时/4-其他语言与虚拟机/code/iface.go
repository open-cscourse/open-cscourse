// Go：接口值长什么样。语言只规定接口值要能回答“它的动态类型是什么、它的值是什么”，
// 下面量到的两个字的布局是 gc 这个实现的做法，不是语言规定。运行：go run iface.go
package main

import (
	"fmt"
	"unsafe"
)

type Shape interface{ Area() int }

type Rect struct{ W, H int }

func (r *Rect) Area() int { return r.W * r.H }

type Tri struct{ W, H int }

func (t *Tri) Area() int { return t.W * t.H / 2 }

// gc 实现里一个非空接口值就是这两个字：前一个指向把动态类型和它的方法表绑在一起的
// 那张表，后一个指向数据本身。
type ifaceRepr struct{ tab, data unsafe.Pointer }

func main() {
	r1, r2, t1 := &Rect{3, 4}, &Rect{5, 6}, &Tri{3, 4}
	var a, b, c Shape = r1, r2, t1
	pa := (*ifaceRepr)(unsafe.Pointer(&a))
	pb := (*ifaceRepr)(unsafe.Pointer(&b))
	pc := (*ifaceRepr)(unsafe.Pointer(&c))
	var empty any = r1
	fmt.Printf("iface sizeof_iface=%d sizeof_any=%d sizeof_ptr=%d sizeof_rect=%d\n",
		unsafe.Sizeof(a), unsafe.Sizeof(empty), unsafe.Sizeof(r1), unsafe.Sizeof(*r1))
	fmt.Printf("iface data_is_object=%v same_type_same_tab=%v diff_type_same_tab=%v\n",
		pa.data == unsafe.Pointer(r1), pa.tab == pb.tab, pa.tab == pc.tab)

	// 类型断言问的正是那张表里记的动态类型。
	_, isRect := a.(*Rect)
	_, isTri := a.(*Tri)
	fmt.Printf("iface area=%d assert_rect=%v assert_tri=%v\n", a.Area(), isRect, isTri)
}
