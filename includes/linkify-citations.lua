-- includes/linkify-citations.lua
--
-- Turns an in-text citation like "(WHO, 2025)" into a link, wherever its key
-- matches an entry in the current page's citation map. The map comes from
-- the Cite column of that country's Section 11 references table (see
-- R/references.R::write_citation_map()), written to _citation_map/<slug>.json
-- while the page's R chunks run, before this filter sees the document.
--
-- A page with no map file (stub countries, about.qmd, help.qmd, ...) is left
-- untouched. A citation with no matching Cite key is left as plain text, not
-- an error -- it just isn't linked yet.

local map = nil

local function load_map()
  if map ~= nil then return map end
  map = {}
  local input = quarto.doc.input_file
  local slug = input and input:match("([^/\\]+)%.qmd$")
  if slug then
    local path = pandoc.path.join({ quarto.project.directory, "_citation_map", slug .. ".json" })
    local f = io.open(path, "r")
    if f then
      local content = f:read("a")
      f:close()
      local ok, decoded = pcall(quarto.json.decode, content)
      if ok and type(decoded) == "table" then map = decoded end
    end
  end
  return map
end

-- Plain author/org-year text never needs markdown escaping or re-parsing;
-- split it on spaces so multi-word keys keep normal word spacing.
local function text_to_inlines(text)
  local out = pandoc.List({})
  local first = true
  for word in text:gmatch("%S+") do
    if not first then out:insert(pandoc.Space()) end
    out:insert(pandoc.Str(word))
    first = false
  end
  return out
end

function Inlines(inlines)
  local cmap = load_map()
  if next(cmap) == nil then return inlines end

  local out = pandoc.List({})
  local i, n = 1, #inlines
  while i <= n do
    local el = inlines[i]
    if el.t == "Str" and el.text:find("(", 1, true) then
      -- Scan forward, tracking paren depth across Str/Space tokens, to find
      -- where this parenthetical run closes (it may be several tokens away:
      -- "(WHO," Space "2025)." are two Str tokens and a Space).
      local j, depth, close_at = i, 0, nil
      while j <= n do
        local e = inlines[j]
        if e.t == "Str" then
          local _, opens = e.text:gsub("%(", "")
          local _, closes = e.text:gsub("%)", "")
          depth = depth + opens - closes
          if depth <= 0 then close_at = j; break end
        elseif e.t ~= "Space" and e.t ~= "SoftBreak" then
          break -- formatting inside the parens (e.g. Emph) -- leave this run alone
        end
        j = j + 1
      end

      local matched = false
      if close_at then
        local run = pandoc.List({})
        for k = i, close_at do run:insert(inlines[k]) end
        local plain = pandoc.utils.stringify(pandoc.Inlines(run))
        -- Isolate the "(...)" span; keep any text glued after the closing
        -- paren (e.g. a sentence-ending period) as a separate trailing Str.
        local inner, trailing = plain:match("^%((.*)%)(.*)$")
        if inner then
          local parts = {}
          for part in (inner .. ";"):gmatch("(.-);%s*") do
            if part ~= "" then parts[#parts + 1] = part end
          end
          local any = false
          for _, p in ipairs(parts) do if cmap[p] ~= nil then any = true end end
          if any then
            out:insert(pandoc.Str("("))
            for pi, part in ipairs(parts) do
              if pi > 1 then
                out:insert(pandoc.Str(";"))
                out:insert(pandoc.Space())
              end
              local url = cmap[part]
              if url then
                out:insert(pandoc.Link(text_to_inlines(part), url))
              else
                for _, node in ipairs(text_to_inlines(part)) do out:insert(node) end
              end
            end
            out:insert(pandoc.Str(")"))
            if trailing and trailing ~= "" then out:insert(pandoc.Str(trailing)) end
            i = close_at + 1
            matched = true
          end
        end
      end
      if not matched then
        out:insert(el)
        i = i + 1
      end
    else
      out:insert(el)
      i = i + 1
    end
  end
  return out
end
