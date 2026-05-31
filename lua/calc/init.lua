local eval = require("calc.eval")
local currency = require("calc.currency")

local M = {}

local ns = vim.api.nvim_create_namespace("calc")

local config = {
    prefix = "",
    hl_value = "Comment",
    hl_error = "ErrorMsg",
    filetype = "calc",
    auto = true,
    align = true,
    align_padding = 2,
    align_min_col = 0,
}

function M.annotate(bufnr)
    bufnr = bufnr or vim.api.nvim_get_current_buf()
    if not vim.api.nvim_buf_is_valid(bufnr) then
        return
    end
    currency.ensure_loaded()
    vim.api.nvim_buf_clear_namespace(bufnr, ns, 0, -1)
    local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
    local results = eval.eval_lines(lines)

    local target_col = 0
    if config.align then
        for i = 1, #lines do
            local r = results[i]
            if r ~= nil and r.err == nil then
                local w = vim.fn.strdisplaywidth(lines[i])
                if w > target_col then
                    target_col = w
                end
            end
        end
        target_col = target_col + config.align_padding
        if target_col < config.align_min_col then
            target_col = config.align_min_col
        end
    end

    for i = 1, #lines do
        local r = results[i]
        if r ~= nil and r.err == nil then
            local text = config.prefix .. eval.format_quantity(r.quantity)
            local hl = config.hl_value
            local opts = {
                virt_text = { { text, hl } },
                hl_mode = "combine",
            }
            if config.align then
                opts.virt_text_win_col = target_col
            else
                opts.virt_text_pos = "eol"
            end
            vim.api.nvim_buf_set_extmark(bufnr, ns, i - 1, 0, opts)
        end
    end
end

function M.clear(bufnr)
    bufnr = bufnr or vim.api.nvim_get_current_buf()
    vim.api.nvim_buf_clear_namespace(bufnr, ns, 0, -1)
end

function M.yank(bufnr)
    bufnr = bufnr or vim.api.nvim_get_current_buf()
    local row = vim.api.nvim_win_get_cursor(0)[1]
    local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
    local results = eval.eval_lines(lines)
    local r = results[row]
    if r == nil or r.err ~= nil then
        vim.notify("calc: no result on line " .. row, vim.log.levels.WARN)
        return
    end
    local text = eval.format_quantity(r.quantity)
    vim.fn.setreg("+", text)
    vim.fn.setreg('"', text)
    vim.notify("calc: copied " .. text)
end

function M.toggle(bufnr)
    bufnr = bufnr or vim.api.nvim_get_current_buf()
    local marks = vim.api.nvim_buf_get_extmarks(bufnr, ns, 0, -1, {})
    if #marks > 0 then
        M.clear(bufnr)
    else
        M.annotate(bufnr)
    end
end

function M.setup(opts)
    if opts ~= nil then
        for k, v in pairs(opts) do
            config[k] = v
        end
    end

    vim.api.nvim_create_user_command("Calc", function()
        M.annotate(0)
    end, {})
    vim.api.nvim_create_user_command("CalcClear", function()
        M.clear(0)
    end, {})
    vim.api.nvim_create_user_command("CalcToggle", function()
        M.toggle(0)
    end, {})
    vim.api.nvim_create_user_command("CalcYank", function()
        M.yank(0)
    end, {})

    if config.auto then
        local group = vim.api.nvim_create_augroup("Calc", { clear = true })
        vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI", "BufEnter" }, {
            group = group,
            callback = function(args)
                if vim.bo[args.buf].filetype == config.filetype then
                    M.annotate(args.buf)
                end
            end,
        })
        currency.on_update(function()
            for _, buf in ipairs(vim.api.nvim_list_bufs()) do
                if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].filetype == config.filetype then
                    M.annotate(buf)
                end
            end
        end)

        vim.api.nvim_create_autocmd("FileType", {
            group = group,
            callback = function(args)
                if vim.bo[args.buf].filetype == config.filetype then
                    M.annotate(args.buf)
                else
                    M.clear(args.buf)
                end
            end,
        })
    end
end

return M
