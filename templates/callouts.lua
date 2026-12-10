-- ::: 要点 ... ::: 之类的 fenced div 转成 templates/style.typ 里的提示框函数。
local map = { ["要点"] = "keypoint", ["前沿"] = "frontier", ["参见"] = "seealso", ["注意"] = "caution" }
function Div(el)
  for _, c in ipairs(el.classes) do
    local f = map[c]
    if f then
      local out = { pandoc.RawBlock("typst", "#" .. f .. "[") }
      for _, b in ipairs(el.content) do table.insert(out, b) end
      table.insert(out, pandoc.RawBlock("typst", "]"))
      return out
    end
  end
end
