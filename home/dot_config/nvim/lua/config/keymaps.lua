################################# MAPPINGS ##################################
-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

--#1 Global keymaps
    --#2 Remove/Replace/Reload: modeline
    vim.keymap.set({'n'}, '<leader>uM', ':doautocmd BufRead<CR>',     { desc = 'Reload Modeline', silent = true })
    vim.keymap.set({'n'}, '<leader>Mw', ':%s/\\s\\+$//<CR>:noh<CR>',  { desc = 'Remove whitespaces at the EOL'})
    vim.keymap.set({'n'}, '<leader>Mc', ':%s/\\r//g<CR>:noh<CR>',     { desc = 'Remove carriage returns'})
    vim.keymap.set({'n'}, '<leader>Mt', ':%s/\\t/    /g<CR>:noh<CR>', { desc = 'Replace tabs with 4 spaces'})
    vim.keymap.set({'n'}, '<leader>MT', ':%s/\\t/    /g<CR>:noh<CR>', { desc = 'Replace tabs with 2 spaces'})

    --#2 Save: buffer, all buffers
    local save_file_and_notify = function()
        vim.cmd('w')
        vim.notify("Saved buffer", vim.log.levels.INFO)
    end
    local save_all_files_and_notify = function()
        vim.cmd('wa')
        vim.notify("Saved all buffers", vim.log.levels.INFO)
    end
    vim.keymap.set({'n', 'i'}, '<C-s>',   save_file_and_notify,      { desc = 'Save buffer',      silent = true })
    vim.keymap.set({'n', 'i'}, '<C-S-s>', save_all_files_and_notify, { desc = 'Save all buffers', silent = true })

    --#2 General keybindings without group
    vim.keymap.set({'i'}, '<C-BS>',     '<C-w>',             { desc = 'Delete words with Ctrl + Backspace', silent = true })
    vim.keymap.set({'v'}, '<leader>p',  '"_dP',              { desc = 'Paste into selection', silent = true })
    vim.keymap.set({'n', 'i'}, '<C-q>', '<ESC>:q<CR>',       { desc = 'Quit',       silent = true })
    vim.keymap.set({'n'}, '<C-S-q>',    '<ESC>:q!<CR>',      { desc = 'Force Quit', silent = true })

    --#2 Command-line window (cmdwin) [Custom Command Window]
    -- [Custom Command Window] START - related part: <C-e> in lua/plugins/blink.cmp.lua
    -- `:` opens the cmdwin as a pop-up = cmdline with Normal/Insert modes
    -- Pop-up: 1-line float where noice's cmdline popup is. Starts in Insert mode, <Esc> -> Normal mode.
    -- <C-e>: pop-up <-> normal cmdwin (bottom split showing history), in Normal and Insert mode.
    -- Close: <Esc> / q (Normal), <C-c> (Normal and Insert). <CR> executes (both modes). History: k/j.
    -- Search (`/`, `?`, `q/`, `q?`): 'cedit' (<C-e>) opens the normal cmdwin; <C-e> there still switches to the pop-up.
    local cmdwin = { win = nil, split_wo = {} } -- open cmdwin and its original (split) window options
    local cmdwin_float_wo = {
        winhighlight = 'Normal:NoiceCmdlinePopup,FloatBorder:NoiceCmdlinePopupBorder,FloatTitle:NoiceCmdlinePopupTitle',
        number = false,
        relativenumber = false,
        signcolumn = 'no',
        statuscolumn = '',
    }

    -- Undocumented (docs say cmdwin is always a full-width split), so pcall: it stays a split if this fails
    local function cmdwin_to_float(win)
        local width = math.min(math.max(60, math.floor(vim.o.columns * 0.5)), vim.o.columns - 4)
        local ok = pcall(vim.api.nvim_win_set_config, win, {
            relative = 'editor',
            row = 2, -- noice "command_palette" preset puts its popup at row 3
            col = math.floor((vim.o.columns - width) / 2),
            width = width,
            height = 1,
            border = 'rounded',
            title = ' Cmdline (' .. vim.fn.getcmdwintype() .. ') ',
            title_pos = 'center',
            zindex = 200,
        })
        if ok then
            for name, value in pairs(cmdwin_float_wo) do vim.wo[win][name] = value end
        end
    end

    local function cmdwin_to_split(win)
        local ok = pcall(vim.api.nvim_win_set_config, win, { split = 'below', win = -1, height = vim.o.cmdwinheight })
        if ok then
            for name, value in pairs(cmdwin.split_wo) do vim.wo[win][name] = value end
        end
    end

    local function cmdwin_toggle()
        local blink = package.loaded['blink.cmp']
        if blink and blink.is_menu_visible() then blink.hide() end -- menu is anchored to the old position
        local win = vim.api.nvim_get_current_win()
        if vim.api.nvim_win_get_config(win).relative == '' then cmdwin_to_float(win) else cmdwin_to_split(win) end
    end

    local function cmd_window_mappings()
        local win = vim.api.nvim_get_current_win()
        cmdwin.win = win
        for name in pairs(cmdwin_float_wo) do cmdwin.split_wo[name] = vim.wo[win][name] end
        if vim.fn.getcmdwintype() == ':' then cmdwin_to_float(win) end -- only Ex commands start as the pop-up

        local close = { buffer = true, desc = 'Close cmdline window' }
        vim.keymap.set({'n'}, 'q',     '<Cmd>quit<CR>', close)
        vim.keymap.set({'n'}, '<Esc>', '<Cmd>quit<CR>', close)
        vim.keymap.set({'n'}, '<C-c>', '<Cmd>quit<CR>', close)
        -- From Insert mode :quit only takes effect once Insert mode ends, hence the <Esc>
        vim.keymap.set({'i'}, '<C-c>', '<Esc><Cmd>quit<CR>', close)
        -- blink.cmp's Insert-mode <C-e> falls back to this in the cmdwin (see lua/plugins/blink.cmp.lua)
        vim.keymap.set({'n', 'i'}, '<C-e>', cmdwin_toggle, { buffer = true, desc = 'Cmdline: pop-up <-> cmdwin' })
    end
    vim.api.nvim_create_autocmd( {"CmdwinEnter"}, { callback = cmd_window_mappings } )
    vim.api.nvim_create_autocmd( {"CmdwinLeave"}, { callback = function() cmdwin.win = nil end } )

    -- blink.cmp only uses its cmdline completion when win_gettype() == 'command', but a floating cmdwin
    -- reports 'popup'. Report 'command' for the open cmdwin (affects Lua callers only).
    local win_gettype = vim.fn.win_gettype
    vim.fn.win_gettype = function(...)
        local nr = ...
        if cmdwin.win and (nr == cmdwin.win or ((nr == nil or nr == 0) and vim.api.nvim_get_current_win() == cmdwin.win)) then
            return 'command'
        end
        return win_gettype(...)
    end

    if not vim.g.vscode then
        -- Built-in `:` + 'cedit' (not `q:`), so counts (`3:` -> `:.,.+2`) and Visual ranges (`:'<,'>`) still work.
        -- Inside the cmdwin `:` stays the plain cmdline (cmdwins can't be nested).
        vim.keymap.set({'n', 'x'}, ':', function()
            return vim.fn.getcmdwintype() == '' and ':' .. vim.o.cedit .. 'A' or ':'
        end, { expr = true, desc = 'Cmdline pop-up (cmdwin)' })
    end
    -- [Custom Command Window] END

    --#2 Terminal mappings
    vim.keymap.set({'t'}, '<ESC><ESC>', '<C-\\><C-n>',       { desc = 'Exit terminal' })
    -- Allow Ctrl+Shift+X to clear the terminal inside Neovim
    vim.keymap.set('t', '<C-S-X>', [[<C-l>]], { desc = "Clear terminal" })

    if not vim.g.vscode then
        -- Track the last-focused snacks terminal, so <C-/> can toggle *that* one
        -- instead of always resolving to id-1 (which is what bare Snacks.terminal.focus does,
        -- because its terminal id is derived from cmd+cwd+env+v:count1, and v:count1 defaults to 1).
        vim.api.nvim_create_autocmd({ "BufEnter", "WinEnter" }, {
            pattern = "*",
            callback = function(ev)
                local meta = vim.b[ev.buf].snacks_terminal
                if meta and meta.id then
                    vim.g.last_term_count = meta.id
                end
            end,
            desc = "Remember last-focused snacks terminal id",
        })

        -- Smart terminal toggle:
        --   * explicit count (e.g. 2<C-/>) always wins
        --   * if focused inside a terminal -> use *its* id (so it hides the one you're in)
        --   * otherwise -> reopen/focus the last-focused terminal (fallback id 1)
        local function smart_term_toggle()
            local count = vim.v.count ~= 0 and vim.v.count1 or nil
            if not count then
                local meta = vim.b.snacks_terminal
                if meta and meta.id then
                    count = meta.id
                else
                    count = vim.g.last_term_count or 1
                end
            end
            Snacks.terminal.focus(nil, { cwd = LazyVim.root(), count = count })
        end

        vim.keymap.set({ "n", "t" }, "<C-/>", smart_term_toggle, { desc = "Terminal (last focused / count)" })
        vim.keymap.set({ "n", "t" }, "<C-_>", smart_term_toggle, { desc = "which_key_ignore" })
    end

    --#2 Show mappings
    vim.keymap.set({'n'}, '<leader>Sr',    '<cmd>LazyRoot<cr>',      { desc = 'Root + cwd + ...', silent = true })

    --#2 Navigation - includes tmux
    -- Source: https://github.com/aserowy/tmux.nvim/issues/92
    if not vim.g.vscode then
        vim.keymap.set("n", "<C-h>", "<cmd>lua require'tmux'.move_left()<cr>",   { desc = "Go to left window" })
        vim.keymap.set("n", "<C-j>", "<cmd>lua require'tmux'.move_bottom()<cr>", { desc = "Go to lower window" })
        vim.keymap.set("n", "<C-k>", "<cmd>lua require'tmux'.move_top()<cr>",    { desc = "Go to upper window" })
        vim.keymap.set("n", "<C-l>", "<cmd>lua require'tmux'.move_right()<cr>",  { desc = "Go to right window" })
    end

--#1 Deleted Lazyvim Keymaps
    -- Buffer control mappings
    vim.keymap.del({"n"}, "<leader>,")
    vim.keymap.del({"n"}, "<leader>bb")
    vim.keymap.del({"n"}, "<leader>bd")
    vim.keymap.del({"n"}, "<leader>bD")
    vim.keymap.del({"n"}, "<leader>bo")

    -- Tabs control mappings
    vim.keymap.del({"n"}, "<leader><Tab>d")
    vim.keymap.del({"n"}, "<leader><Tab>f")
    vim.keymap.del({"n"}, "<leader><Tab>l")
    vim.keymap.del({"n"}, "<leader><Tab>o")
    vim.keymap.del({"n"}, "<leader><Tab>[")
    vim.keymap.del({"n"}, "<leader><Tab>]")
    vim.keymap.del({"n"}, "<leader><Tab><Tab>")

    -- File/Find group
    vim.keymap.del({"n"}, "<leader>fn")
    --vim.keymap.del({"n"}, "<leader>ft")
    -- TODO: Add mapping for opening terminal in cwd and generally some multiple terminals plugin
    vim.keymap.del({"n"}, "<leader>fT")
    vim.keymap.del({"n"}, "<leader>fc")
    vim.keymap.del({"n"}, "<leader>fe")
    vim.keymap.del({"n"}, "<leader>fE")

    -- Search group
    -- HACK: It should be disabled if such keys aren't registred instead of vscode variable guard
    if not vim.g.vscode then
    vim.keymap.del({"n"}, "<leader>n")
    vim.keymap.del({"n"}, "<leader>sn")
    vim.keymap.del({"n"}, "<leader>sna")
    vim.keymap.del({"n"}, "<leader>snd")
    vim.keymap.del({"n"}, "<leader>snh")
    vim.keymap.del({"n"}, "<leader>snl")
    vim.keymap.del({"n"}, "<leader>snt")

    -- Code group
    vim.keymap.del("n", "<leader>cm")
    vim.keymap.del("n", "<leader>l")
    vim.keymap.del("n", "<leader>L")
    end

    --#2 Alternative mappings for deleted
    vim.keymap.set("n", "<leader>al", "<cmd>Lazy<cr>", { desc = "Lazy (plugins)" })
    vim.keymap.set("n", "<leader>ae", "<cmd>LazyExtra<cr>", { desc = "Lazy Extras" })
    vim.keymap.set("n", "<leader>am", "<cmd>Mason<cr>", { desc = "Mason (LSP)" })
    vim.keymap.set("n", "<leader>aL", function() LazyVim.news.changelog() end, { desc = "LazyVim Changelog" })
    vim.keymap.set("n", "<leader>al", "<cmd>Lazy<cr>", { desc = "Lazy (plugins)" })
    vim.keymap.set("n", "<leader>ae", "<cmd>LazyExtra<cr>", { desc = "Lazy Extras" })
    vim.keymap.set("n", "<leader>sn", function() Snacks.picker.notifications() end, { desc = "Notifications" })
    -- HACK: Setting keybinding in plugin config file causes load order problem - 50% of the time keybinding isn't working.
    vim.keymap.set("n", "<leader>fp", function() require('telescope').extensions.project.project() end, { desc = "Projects (custom)" })

--#1 VSCODE
    --#2 Opening files in VScode
    -- TODO: If neovim isn't connected to server, then start server, connect to it and restore session; need to make server names better - more unique and still consistant
    vim.keymap.set('n', '<leader>vc', function()
        local file = vim.fn.expand('%:p')
        local line = vim.fn.line('.')
        local col = vim.fn.col('.')
        -- Use the current working directory to tell VS Code which project window to target
        local cwd = vim.fn.getcwd()

        -- Construct the command:
        -- -r: reuse the window matching the path
        -- -g: goto line/col
        local cmd = string.format("code -r -g '%s' '%s:%d:%d'", cwd, file, line, col)

        vim.fn.jobstart(cmd, { detach = true })
    end, { desc = "Return to specific VS Code instance" })

    --#2 Vscode-Only Keymaps
    if vim.g.vscode then
        local vscode = require("vscode")
        local tl = vim.g.tabLeader

        ----------------------------------------------------------------
        -- NAVIGATION (Next/Prev/First/Last)
        ----------------------------------------------------------------
        -- We map both bufLeader and tabLeader to the same actions in VSCode
        local function map(key, cmd)
            vim.keymap.set("n", key, function() vscode.call(cmd) end)
        end

        map(tl .. "j", "workbench.action.previousEditor")
        map(tl .. "k", "workbench.action.nextEditor")
        map(      "H", "workbench.action.previousEditor")
        map(      "L", "workbench.action.nextEditor")
        map(tl .. "J", "workbench.action.firstEditorInGroup")
        map(tl .. "K", "workbench.action.lastEditorInGroup")

        ----------------------------------------------------------------
        -- MOVE (Step / To Edges)
        ----------------------------------------------------------------
        map(tl .. "h", "workbench.action.moveEditorLeftInGroup")
        map(tl .. "l", "workbench.action.moveEditorRightInGroup")
        map(tl .. "H", "workbench.action.moveEditorToFirstPosition") -- FAIL
        map(tl .. "L", "workbench.action.moveEditorToLastPosition")  -- FAIL

        ----------------------------------------------------------------
        -- CREATE & CLOSE
        ----------------------------------------------------------------
        -- New file/buffer
        map(tl .. "n",  "workbench.action.files.newUntitledFile")
        -- Close Active
        map(tl .. "q",  "workbench.action.closeActiveEditor")
        -- Close Others/Bulk
        map(tl .. "Qo", "workbench.action.closeOtherEditors")
        map(tl .. "Qh", "workbench.action.closeEditorsToTheLeft")
        map(tl .. "Ql", "workbench.action.closeEditorsToTheRight")

        ----------------------------------------------------------------
        -- PICKER / SWITCH
        ----------------------------------------------------------------
        -- Switch to last used editor (Equivalent to <cmd>e #<CR>)
        local recent_tab_toggle = true
        vim.keymap.set("n", tl .. "w", function()
            if recent_tab_toggle then
                vscode.call("workbench.action.openPreviousRecentlyUsedEditorInGroup")
            else
                vscode.call("workbench.action.openNextRecentlyUsedEditorInGroup")
            end
            recent_tab_toggle = not recent_tab_toggle
        end, { desc = "Toggle recent tab" })

        -- Find buffer (Open the VSCode "Open Editors" picker)
        map(tl .. ";", "workbench.action.showAllEditors")

        ----------------------------------------------------------------
        -- PINNING
        ----------------------------------------------------------------
        map(tl .. "p", "workbench.action.pinEditor")
        map(tl .. "P", "workbench.action.unpinEditor")


        map("<leader>e",      "workbench.view.explorer")
        map("<C-S-1><Tab>",   "workbench.action.toggleSidebarVisibility")
        map("<C-S-1><Space>", "workbench.action.togglePanel")
        map("<C-S-1><CR>",    "workbench.action.toggleAuxiliaryBar")


        map("<C-q>",          "notebook.cell.quitEdit")
    end

-- vim: foldmethod=marker foldmarker=--#,--+ textwidth=120 colorcolumn=121 nowrap foldlevel=0

