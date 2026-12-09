-- printmaid: renders ```mermaid and ```plantuml code blocks to images.
--
-- Settings come from document metadata or, failing that, environment
-- variables set by the printmaid wrapper:
--   printmaid-target  / PRINTMAID_TARGET   latex | typst (default: latex)
--   mermaid-theme     / PRINTMAID_MERMAID_THEME
--   mermaid-config    / PRINTMAID_MERMAID_CONFIG   path to a mermaid JSON config
--   PRINTMAID_PUPPETEER_CONFIG   puppeteer JSON config, e.g. which Chrome to use
--   mmdc / PRINTMAID_MMDC, plantuml / PRINTMAID_PLANTUML, rsvg-convert / PRINTMAID_RSVG

local system = require 'pandoc.system'

local opts = {
  target = os.getenv('PRINTMAID_TARGET') or 'latex',
  mermaid_theme = os.getenv('PRINTMAID_MERMAID_THEME') or 'default',
  mermaid_config = os.getenv('PRINTMAID_MERMAID_CONFIG'),
  puppeteer_config = os.getenv('PRINTMAID_PUPPETEER_CONFIG'),
  mmdc = os.getenv('PRINTMAID_MMDC') or 'mmdc',
  plantuml = os.getenv('PRINTMAID_PLANTUML') or 'plantuml',
  rsvg = os.getenv('PRINTMAID_RSVG') or 'rsvg-convert',
}

local MIME = { pdf = 'application/pdf', svg = 'image/svg+xml', png = 'image/png' }

local function meta_string(meta, key)
  if meta[key] ~= nil then
    return pandoc.utils.stringify(meta[key])
  end
end

local function read_meta(meta)
  opts.target = meta_string(meta, 'printmaid-target') or opts.target
  opts.mermaid_theme = meta_string(meta, 'mermaid-theme') or opts.mermaid_theme
  opts.mermaid_config = meta_string(meta, 'mermaid-config') or opts.mermaid_config
end

local function read_file(path)
  local f = assert(io.open(path, 'rb'))
  local data = f:read('a')
  f:close()
  return data
end

local function write_file(path, data)
  local f = assert(io.open(path, 'wb'))
  f:write(data)
  f:close()
end

local function has_command(cmd)
  return os.execute('command -v ' .. cmd .. ' >/dev/null 2>&1')
end

-- mermaid-cli 12 fits PDFs to the diagram by default and rejects --pdfFit,
-- older versions need it.
local mmdc_needs_pdffit
local function pdffit_args()
  if mmdc_needs_pdffit == nil then
    local ok, help = pcall(pandoc.pipe, opts.mmdc, { '--help' }, '')
    mmdc_needs_pdffit = ok and help:find('--pdfFit', 1, true) ~= nil
  end
  return mmdc_needs_pdffit and { '--pdfFit' } or {}
end

local function render_mermaid(code, dir)
  local input = pandoc.path.join({ dir, 'diagram.mmd' })
  local output = pandoc.path.join({ dir, 'diagram.pdf' })
  write_file(input, code)
  local args = { '--quiet', '--input', input, '--output', output,
    '--theme', opts.mermaid_theme, '--backgroundColor', 'white' }
  for _, arg in ipairs(pdffit_args()) do
    table.insert(args, arg)
  end
  if opts.puppeteer_config and opts.puppeteer_config ~= '' then
    table.insert(args, '--puppeteerConfigFile')
    table.insert(args, opts.puppeteer_config)
  end
  if opts.mermaid_config and opts.mermaid_config ~= '' then
    table.insert(args, '--configFile')
    table.insert(args, opts.mermaid_config)
  end
  pandoc.pipe(opts.mmdc, args, '')
  return read_file(output), 'pdf'
end

local function render_plantuml(code)
  if not code:match('^%s*@start') then
    code = '@startuml\n' .. code .. '\n@enduml\n'
  end
  local svg_args = { '-tsvg', '-pipe', '-charset', 'UTF-8' }
  -- typst renders PlantUML's SVG text with broken letter spacing, so both
  -- targets get a PDF when rsvg-convert is there.
  if has_command(opts.rsvg) then
    return pandoc.pipe(opts.rsvg, { '--format', 'pdf' }, pandoc.pipe(opts.plantuml, svg_args, code)), 'pdf'
  end
  if opts.target == 'typst' then
    return pandoc.pipe(opts.plantuml, svg_args, code), 'svg'
  end
  return pandoc.pipe(opts.plantuml, { '-tpng', '-pipe', '-charset', 'UTF-8', '-Sdpi=300' }, code), 'png'
end

local RENDERERS = {
  mermaid = 'mermaid',
  plantuml = 'plantuml',
  puml = 'plantuml',
}

local function render(kind, code)
  return system.with_temporary_directory('printmaid', function(dir)
    if kind == 'mermaid' then
      return render_mermaid(code, dir)
    end
    return render_plantuml(code)
  end)
end

local function diagram_block(block)
  local kind
  for _, class in ipairs(block.classes) do
    kind = kind or RENDERERS[class]
  end
  if not kind then
    return nil
  end

  local ok, data, ext = pcall(render, kind, block.text)
  if not ok then
    io.stderr:write(string.format('printmaid: %s diagram failed:\n%s\n', kind, tostring(data)))
    error('printmaid: could not render a ' .. kind .. ' diagram', 0)
  end

  local name = 'printmaid-' .. pandoc.sha1(kind .. block.text) .. '.' .. ext
  pandoc.mediabag.insert(name, MIME[ext], data)

  local attr = block.attr:clone()
  attr.classes = {}
  local caption = attr.attributes.caption
  attr.attributes.caption = nil

  if caption then
    local inlines = pandoc.utils.blocks_to_inlines(pandoc.read(caption, 'markdown').blocks)
    local fig_attr = pandoc.Attr(attr.identifier)
    attr.identifier = ''
    return pandoc.Figure(pandoc.Plain { pandoc.Image(inlines, name, '', attr) }, { inlines }, fig_attr)
  end
  return pandoc.Para { pandoc.Image({}, name, '', attr) }
end

return {
  { Meta = read_meta },
  { CodeBlock = diagram_block },
}
