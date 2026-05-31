local M = {}

local rates = {}
local last_fetched = 0
local inflight = false
local listeners = {}

local MAX_AGE = 3600
local ENDPOINT = "https://open.er-api.com/v6/latest/USD"

local function cache_path()
    return vim.fn.stdpath("cache") .. "/calc_rates.json"
end

local function load_cache()
    local path = cache_path()
    local f = io.open(path, "r")
    if f == nil then
        return
    end
    local content = f:read("*a")
    f:close()
    local ok, decoded = pcall(vim.json.decode, content)
    if not ok or type(decoded) ~= "table" then
        return
    end
    if type(decoded.rates) == "table" then
        rates = decoded.rates
    end
    if type(decoded.fetched) == "number" then
        last_fetched = decoded.fetched
    end
end

local function save_cache()
    local path = cache_path()
    local f = io.open(path, "w")
    if f == nil then
        return
    end
    f:write(vim.json.encode({ rates = rates, fetched = last_fetched }))
    f:close()
end

local function notify()
    for _, cb in ipairs(listeners) do
        cb()
    end
end

function M.on_update(cb)
    listeners[#listeners + 1] = cb
end

function M.rate(code)
    code = code:upper()
    if code == "USD" then
        return 1.0
    end
    return rates[code]
end

function M.ensure_loaded()
    local now = os.time()
    local stale = (now - last_fetched) > MAX_AGE
    if inflight or not stale then
        return
    end
    inflight = true
    vim.system({ "curl", "-s", "--max-time", "10", ENDPOINT }, { text = true }, function(out)
        vim.schedule(function()
            inflight = false
            if out.code ~= 0 or out.stdout == nil or out.stdout == "" then
                return
            end
            local ok, decoded = pcall(vim.json.decode, out.stdout)
            if not ok or type(decoded) ~= "table" or type(decoded.rates) ~= "table" then
                return
            end
            local new_rates = {}
            for code, v in pairs(decoded.rates) do
                if type(v) == "number" then
                    new_rates[code:upper()] = v
                end
            end
            rates = new_rates
            last_fetched = os.time()
            save_cache()
            notify()
        end)
    end)
end

load_cache()

return M
