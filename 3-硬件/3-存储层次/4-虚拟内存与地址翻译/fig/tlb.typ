// TLB 在翻译路径中的位置。用法：
//   typst compile --root <仓库根> --input path=hit tlb.typ tlb-hit.svg
// path 为 hit 时蓝色标出 TLB 与命中的路径，为 miss 时蓝色标出缺失后遍历页表并填充 TLB 的路径。
#import "common.typ": *
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)
#let path = sys.inputs.at("path", default: "hit")
#let hit = path == "hit"
#canvas(length: 0.75cm, {
  import draw: *
  unit(false, (0, 3.0), (2.4, 4.6), [CPU\ #small[load/store]])
  wire(false, (2.4, 3.8), (4.4, 3.8))
  content((3.4, 3.85), anchor: "south", small[虚拟地址])
  // TLB
  unit(hit, (4.4, 2.6), (8.4, 5.0), [*TLB*\ #small[虚拟页号 → 物理页号\ 和权限位]], state: false)
  // 命中
  wire(hit, (8.4, 3.8), (11.2, 3.8))
  content((9.8, 3.85), anchor: "south", text(size: 6.5pt, fill: if hit { accent } else { ink })[命中：物理地址])
  unit(false, (11.2, 2.6), (14.6, 5.0), [*物理内存*\ #small[数据与页表]])
  // 缺失
  wire(not hit, (6.4, 2.6), (6.4, 0.8))
  content((6.5, 1.7), anchor: "west", text(size: 6.5pt, fill: if hit { ink } else { accent })[缺失])
  unit(not hit, (4.6, -0.6), (8.2, 0.8), [*页表遍历器*\ #small[读页表项（硬件或软件）]])
  wire(not hit, (8.2, 0.1), (12.9, 0.1), (12.9, 2.6))
  content((10.5, 0.15), anchor: "south", text(size: 6.5pt, fill: if hit { ink } else { accent })[读页表项])
  // 填充
  wire(not hit, (5.0, 0.8), (5.0, 2.6))
  content((4.9, 1.7), anchor: "east", text(size: 6.5pt, fill: if hit { ink } else { accent })[填入 TLB])
})
