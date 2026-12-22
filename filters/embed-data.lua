--[[
embed-data.lua: put each bibliography entry's data into the rendered page.

Run it after the citation processor:

  pandoc index.md --citeproc --lua-filter filters/embed-data.lua ...

For every reference Pandoc rendered, the filter
  1. marks the entry with its language (lang="ja", lang="fr", ...), so screen
     readers and browsers handle titles in other languages correctly;
  2. adds a COinS span (an OpenURL ContextObject in an empty <span>), the
     format Zotero's browser connector has read for years;
  3. adds the reference to one schema.org JSON-LD block in the page head,
     the format search engines and newer tools read.

The filter writes no English text into the page, so a translated lesson can
use it unchanged.
]]

local stringify = pandoc.utils.stringify

-- Text of a field, whatever type Pandoc gave it, or nil when empty.
local function text(v)
  if v == nil then return nil end
  local s = stringify(v)
  if s == '' then return nil end
  return s
end

-- "2014", "2014-03", or "2014-03-19" from a CSL date.
local function iso_date(d)
  if not d or not d['date-parts'] or not d['date-parts'][1] then return nil end
  local parts = d['date-parts'][1]
  local out = {}
  for i, p in ipairs(parts) do
    local n = tonumber(stringify(p))
    if not n then break end
    out[i] = (i == 1) and string.format('%04d', n) or string.format('%02d', n)
  end
  if #out == 0 then return nil end
  return table.concat(out, '-')
end

-- Languages that write a person's family name first, with no space.
local FAMILY_FIRST = { ja = true, zh = true, ko = true }

local function people(list, lang)
  if not list then return nil end
  local family_first = FAMILY_FIRST[(lang or ''):sub(1, 2)]
  local out = {}
  for _, a in ipairs(list) do
    local p = { ['@type'] = 'Person' }
    if a.literal then
      p.name = text(a.literal)
    else
      p.familyName = text(a.family)
      p.givenName = text(a.given)
      if family_first then
        p.name = (p.familyName or '') .. (p.givenName or '')
      else
        p.name = table.concat({ p.givenName or '', p.familyName or '' }, ' '):gsub('^ ', ''):gsub(' $', '')
      end
    end
    out[#out + 1] = p
  end
  if #out == 0 then return nil end
  return out
end

local SCHEMA_TYPE = {
  ['article-journal'] = 'ScholarlyArticle',
  ['chapter'] = 'Chapter',
  ['book'] = 'Book',
  ['post-weblog'] = 'BlogPosting',
}

-- One reference as a schema.org object.
local function schema(r)
  local doi = text(r.DOI)
  local lang = text(r.language)
  local o = {
    ['@type'] = SCHEMA_TYPE[r.type] or 'CreativeWork',
    ['@id'] = doi and ('https://doi.org/' .. doi) or nil,
    name = text(r.title),
    author = people(r.author, lang),
    editor = people(r.editor, lang),
    translator = people(r.translator, lang),
    datePublished = iso_date(r.issued),
    inLanguage = text(r.language),
    pagination = text(r.page),
    url = text(r.URL),
    isbn = text(r.ISBN),
  }
  if text(r.publisher) then
    o.publisher = { ['@type'] = 'Organization', name = text(r.publisher) }
  end
  if doi then
    o.identifier = { ['@type'] = 'PropertyValue', propertyID = 'DOI', value = doi }
  end
  local container = text(r['container-title'])
  if r.type == 'article-journal' and container then
    -- Article -> issue -> volume -> journal, as schema.org describes it.
    local part = { ['@type'] = 'Periodical', name = container, issn = text(r.ISSN) }
    if text(r.volume) then
      part = { ['@type'] = 'PublicationVolume', volumeNumber = text(r.volume), isPartOf = part }
    end
    if text(r.issue) then
      part = { ['@type'] = 'PublicationIssue', issueNumber = text(r.issue), isPartOf = part }
    end
    o.isPartOf = part
  elseif r.type == 'chapter' and container then
    o.isPartOf = { ['@type'] = 'Book', name = container, isbn = text(r.ISBN) }
    o.isbn = nil
  elseif container then
    o.isPartOf = { ['@type'] = 'CreativeWork', name = container }
  end
  return o
end

local function urlencode(s)
  return (s:gsub('[^%w%-%._~]', function(c)
    return string.format('%%%02X', string.byte(c))
  end))
end

-- One reference as a COinS title attribute (an OpenURL 1.0 KEV string).
local function coins(r)
  local kv = { { 'ctx_ver', 'Z39.88-2004' } }
  local function add(k, v) if v then kv[#kv + 1] = { k, v } end end
  local t = r.type
  local title, container = text(r.title), text(r['container-title'])
  if t == 'article-journal' then
    add('rft_val_fmt', 'info:ofi/fmt:kev:mtx:journal')
    add('rft.genre', 'article')
    add('rft.atitle', title)
    add('rft.jtitle', container)
    add('rft.volume', text(r.volume))
    add('rft.issue', text(r.issue))
    add('rft.pages', text(r.page))
    add('rft.issn', text(r.ISSN))
  elseif t == 'book' or t == 'chapter' then
    add('rft_val_fmt', 'info:ofi/fmt:kev:mtx:book')
    if t == 'chapter' then
      add('rft.genre', 'bookitem')
      add('rft.atitle', title)
      add('rft.btitle', container)
    else
      add('rft.genre', 'book')
      add('rft.btitle', title)
    end
    add('rft.pub', text(r.publisher))
    add('rft.place', text(r['publisher-place']))
    add('rft.isbn', text(r.ISBN))
  else
    -- Dublin Core for everything else, blog posts included.
    add('rft_val_fmt', 'info:ofi/fmt:kev:mtx:dc')
    add('rft.title', title)
    add('rft.type', t)
    add('rft.source', container)
  end
  for _, a in ipairs(r.author or {}) do
    if a.literal then
      add(t == 'post-weblog' and 'rft.creator' or 'rft.au', text(a.literal))
    elseif t == 'post-weblog' or (t ~= 'article-journal' and t ~= 'book' and t ~= 'chapter') then
      add('rft.creator', table.concat({ text(a.given) or '', text(a.family) or '' }, ' '):gsub('^ ', ''))
    else
      add('rft.au', table.concat({ text(a.family) or '', text(a.given) or '' }, ', '):gsub(', $', ''))
    end
  end
  add('rft.date', iso_date(r.issued))
  add('rft.language', text(r.language))
  local doi = text(r.DOI)
  if doi then add('rft_id', 'info:doi/' .. doi) end
  add('rft_id', text(r.URL))
  local out = {}
  for i, p in ipairs(kv) do out[i] = p[1] .. '=' .. urlencode(p[2]) end
  -- In an HTML attribute the separators must be written &amp;.
  return table.concat(out, '&amp;')
end

function Pandoc(doc)
  local by_id = {}
  for _, r in ipairs(pandoc.utils.references(doc)) do by_id[r.id] = r end

  local graph = {}
  doc.blocks = doc.blocks:walk {
    Div = function(div)
      local id = div.identifier:match('^ref%-(.+)$')
      local r = id and by_id[id]
      if not r then return nil end
      graph[#graph + 1] = schema(r)
      if text(r.language) then div.attributes.lang = text(r.language) end
      local span = pandoc.RawInline('html',
        '<span class="Z3988" title="' .. coins(r) .. '"></span>')
      local last = div.content[#div.content]
      if last and (last.t == 'Para' or last.t == 'Plain') then
        last.content:insert(span)
      else
        div.content:insert(pandoc.Plain { span })
      end
      return div
    end,
  }

  if #graph > 0 then
    local json = pandoc.json.encode {
      ['@context'] = 'https://schema.org',
      ['@graph'] = graph,
    }
    -- Keep "</script>" inside a string from closing the element.
    json = json:gsub('</', '<\\/')
    local head = doc.meta['header-includes']
    if head == nil then
      head = pandoc.MetaList {}
    elseif pandoc.utils.type(head) ~= 'List' then
      head = pandoc.MetaList { head }
    end
    head:insert(pandoc.MetaBlocks {
      pandoc.RawBlock('html', '<script type="application/ld+json">' .. json .. '</script>'),
    })
    doc.meta['header-includes'] = head
  end
  return doc
end
