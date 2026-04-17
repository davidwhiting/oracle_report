-- mermaid.lua
-- Convert fenced code blocks ```mermaid into <pre class="mermaid">...</pre>
function CodeBlock(el)
  -- Pandoc parses ```mermaid as a CodeBlock with class "mermaid"
  if el.classes:includes("mermaid") then
    local html = '<pre class="mermaid">\n' .. el.text .. '\n</pre>'
    return pandoc.RawBlock("html", html)
  end
end

