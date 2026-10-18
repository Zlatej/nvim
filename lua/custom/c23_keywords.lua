-- blink.cmp source for C23 keywords that clangd doesn't complete in C files.
-- Delete once clangd offers them itself.
local keywords = {
  'bool',
  'true',
  'false',
  'alignas',
  'alignof',
  'constexpr',
  'static_assert',
  'thread_local',
  'typeof',
  'typeof_unqual',
  'nullptr',
}

--- @class blink.cmp.Source
local source = {}

function source.new() return setmetatable({}, { __index = source }) end

function source:enabled() return vim.bo.filetype == 'c' end

function source:get_completions(_, callback)
  local kind = require('blink.cmp.types').CompletionItemKind.Keyword
  local items = {}
  for _, word in ipairs(keywords) do
    table.insert(items, { label = word, kind = kind, insertTextFormat = vim.lsp.protocol.InsertTextFormat.PlainText })
  end
  callback { items = items, is_incomplete_backward = false, is_incomplete_forward = false }
end

return source
