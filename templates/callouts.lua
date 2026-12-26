-- ::: 要点 ... ::: 之类的 fenced div 转成 templates/style.typ 里的提示框函数。
local map = { ["要点"] = "keypoint", ["小贴士"] = "tip", ["前沿"] = "frontier", ["参见"] = "seealso", ["注意"] = "caution" }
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

-- 幻灯片排版用的两种 div：
--   ::: {.并排 left=45%}   第一个块放左栏，其余放右栏（例如左边示意图、右边代码）
--   ::: {.上下 top=45%}    第一个块放上方，其余放下方
-- 都在 templates/style.typ 里定义（sidebyside / stacked）。
local layouts = { ["并排"] = { "sidebyside", "left", "50%" }, ["上下"] = { "stacked", "top", "auto" } }
local old_div = Div
function Div(el)
  for _, c in ipairs(el.classes) do
    local l = layouts[c]
    if l then
      local arg = el.attributes[l[2]] or l[3]
      local out = { pandoc.RawBlock("typst", "#" .. l[1] .. "(" .. l[2] .. ": " .. arg .. ")[") }
      for i, b in ipairs(el.content) do
        if i == 2 then table.insert(out, pandoc.RawBlock("typst", "][")) end
        table.insert(out, b)
      end
      table.insert(out, pandoc.RawBlock("typst", "]"))
      return out
    end
  end
  return old_div(el)
end

-- <!-- 大纲 某主题 --> 在当前幻灯片上记一个大纲条目，小节目录页据此列出大纲
function RawBlock(el)
  if el.format == "html" then
    local t = el.text:match("^<!%-%-%s*大纲%s+(.-)%s*%-%->$")
    if t then return pandoc.RawBlock("typst", "#metadata[" .. t .. "]<oc-topic>") end
  end
end
