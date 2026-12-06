-- Center code when only one window is open: an empty, unfocusable padding split on the left.
-- (not 'statuscolumn' padding: its width is hard-capped at ~46 cols, too little on wide screens)
local code_width = 120 -- matches colorcolumn
vim.g.center_code = true
local function is_pad(w) return vim.w[w].center_pad == true end
local function real_wins()
  return vim.tbl_filter(
    function(w) return vim.api.nvim_win_get_config(w).relative == '' and not is_pad(w) end,
    vim.api.nvim_tabpage_list_wins(0)
  )
end
local function pad_win()
  for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if is_pad(w) then return w end
  end
end
local function apply_center(alone)
  -- schedule: WinClosed fires before the window is actually gone
  vim.schedule(function()
    local wins, pw = real_wins(), pad_win()
    local pad = 0
    if vim.g.center_code and alone and #wins == 1 then
      local textoff = vim.fn.getwininfo(wins[1])[1].textoff -- sign + number columns
      -- -1: the padding window's separator column
      pad = math.floor((vim.o.columns - textoff - code_width) / 2) - 1
    end
    if pad < 1 then
      if pw then vim.api.nvim_win_close(pw, true) end
      return
    end
    if pw then return vim.api.nvim_win_set_width(pw, pad) end
    local buf = vim.api.nvim_create_buf(false, true)
    vim.bo[buf].bufhidden = 'wipe'
    pw = vim.api.nvim_open_win(buf, false, { split = 'left', win = wins[1], width = pad, focusable = false, style = 'minimal' })
    vim.w[pw].center_pad = true
    vim.wo[pw].winfixwidth = true
    vim.wo[pw].winfixbuf = true
    vim.wo[pw].fillchars = 'eob: ,vert: '
    vim.wo[pw].winhighlight = 'NormalNC:Normal,WinSeparator:Normal,StatusLine:Normal,StatusLineNC:Normal'
    vim.wo[pw].statusline = ' '
  end)
end
-- never land in the padding window (<C-w>h, mouse, ...)
vim.api.nvim_create_autocmd('WinEnter', {
  callback = function()
    if is_pad(0) then vim.cmd 'wincmd l' end
  end,
})
-- :q on the code window should quit nvim, not leave the padding window behind
vim.api.nvim_create_autocmd('QuitPre', {
  callback = function()
    local pw = pad_win()
    if pw and #real_wins() == 1 then vim.api.nvim_win_close(pw, true) end
  end,
})
-- read env once: vim.env can't be used inside vim.system callbacks (fast event context)
local in_tmux, tmux_pane, in_hypr = vim.env.TMUX ~= nil, vim.env.TMUX_PANE or '', vim.env.HYPRLAND_INSTANCE_SIGNATURE ~= nil
-- only pad when nvim's tmux pane is alone in its window or zoomed (tmux resizes trigger VimResized)
local function tmux_alone(cb)
  if not in_tmux then return cb(true) end
  vim.system({ 'tmux', 'display-message', '-p', '-t', tmux_pane, '#{window_panes} #{window_zoomed_flag}' }, { text = true }, function(r)
    local panes, zoomed = (r.stdout or ''):match '(%d+) (%d)'
    cb(not panes or panes == '1' or zoomed == '1')
  end)
end
-- only pad when the terminal is alone on its Hyprland workspace or fullscreen (e.g. not half of an ultrawide)
-- shortcut: reads the *active* workspace, assumes nvim is on it (FocusGained re-checks when you come back)
local function hypr_alone(cb)
  if not in_hypr then return cb(true) end
  vim.system({ 'hyprctl', 'activeworkspace', '-j' }, { text = true }, function(r)
    local ok, ws = pcall(vim.json.decode, r.stdout or '')
    cb(not ok or ws.windows <= 1 or ws.hasfullscreen)
  end)
end
local function center_code()
  tmux_alone(function(t)
    if not t then return apply_center(false) end
    hypr_alone(apply_center)
  end)
end
vim.api.nvim_create_autocmd({ 'VimEnter', 'VimResized', 'WinNew', 'WinClosed', 'TabEnter', 'FocusGained' }, { callback = center_code })
vim.api.nvim_create_user_command('CenterToggle', function()
  vim.g.center_code = not vim.g.center_code
  center_code()
end, { desc = 'Toggle centering code in a single window' })
