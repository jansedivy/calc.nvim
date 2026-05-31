local Units = require("calc.units")

local M = {}

local unpack_fn = table.unpack or unpack

local TOKEN_NUMBER = 1
local TOKEN_IDENT = 2
local TOKEN_OP = 3
local TOKEN_LPAREN = 4
local TOKEN_RPAREN = 5
local TOKEN_COMMA = 6
local TOKEN_EOF = 7
local TOKEN_STR = 8

local function tokenize(src)
    local tokens = {}
    local i = 1
    local n = #src
    while i <= n do
        local c = src:sub(i, i)
        if c == " " or c == "\t" then
            i = i + 1
        elseif c:match("[%d%.]") then
            -- Spaces between digits/dot are tolerated: "1 000", "1 . 5" both
            -- parse as one number. The number ends at the first non-space
            -- character that isn't a digit or a (first) dot.
            local buf = ""
            local seen_dot = false
            while i <= n do
                local cur = src:sub(i, i)
                if cur:match("%d") then
                    buf = buf .. cur
                    i = i + 1
                elseif cur == "." and not seen_dot then
                    buf = buf .. cur
                    seen_dot = true
                    i = i + 1
                elseif cur == " " then
                    local j = i + 1
                    while j <= n and src:sub(j, j) == " " do
                        j = j + 1
                    end
                    if j > n then break end
                    local nxt = src:sub(j, j)
                    if nxt:match("%d") then
                        i = j
                    elseif nxt == "." and not seen_dot then
                        i = j
                    else
                        break
                    end
                else
                    break
                end
            end
            local num = tonumber(buf)
            if num == nil then
                return nil, "bad number"
            end
            tokens[#tokens + 1] = { kind = TOKEN_NUMBER, value = num }
        elseif c:match("[%a_]") then
            local j = i
            while j <= n and src:sub(j, j):match("[%w_]") do
                j = j + 1
            end
            tokens[#tokens + 1] = { kind = TOKEN_IDENT, value = src:sub(i, j - 1) }
            i = j
        elseif c == "+" or c == "-" or c == "*" or c == "/" or c == "%" or c == "^" then
            tokens[#tokens + 1] = { kind = TOKEN_OP, value = c }
            i = i + 1
        elseif c == "(" then
            tokens[#tokens + 1] = { kind = TOKEN_LPAREN }
            i = i + 1
        elseif c == ")" then
            tokens[#tokens + 1] = { kind = TOKEN_RPAREN }
            i = i + 1
        elseif c == "," then
            tokens[#tokens + 1] = { kind = TOKEN_COMMA }
            i = i + 1
        elseif c == '"' or c == "'" then
            local quote = c
            local j = i + 1
            while j <= n and src:sub(j, j) ~= quote do
                j = j + 1
            end
            if j > n then
                return nil, "unterminated string"
            end
            tokens[#tokens + 1] = { kind = TOKEN_STR, value = src:sub(i + 1, j - 1) }
            i = j + 1
        elseif c:byte() > 127 then
            -- Skip stray multi-byte chars we don't recognize.
            i = i + 1
        else
            return nil, "unexpected char '" .. c .. "'"
        end
    end
    tokens[#tokens + 1] = { kind = TOKEN_EOF }
    return tokens
end

local FUNCS = {
    sqrt = math.sqrt,
    cbrt = function(x) return x ^ (1 / 3) end,
    abs = math.abs,
    floor = math.floor,
    ceil = math.ceil,
    round = function(x) return math.floor(x + 0.5) end,
    sin = math.sin,
    cos = math.cos,
    tan = math.tan,
    asin = math.asin,
    acos = math.acos,
    atan = math.atan,
    sinh = function(x) return (math.exp(x) - math.exp(-x)) / 2 end,
    cosh = function(x) return (math.exp(x) + math.exp(-x)) / 2 end,
    tanh = function(x)
        local e1 = math.exp(x)
        local e2 = math.exp(-x)
        return (e1 - e2) / (e1 + e2)
    end,
    ln = math.log,
    log = function(x) return math.log(x, 10) end,
    log2 = function(x) return math.log(x, 2) end,
    exp = math.exp,
    min = math.min,
    max = math.max,
    pow = function(a, b) return a ^ b end,
    gcd = function(...)
        local n = select("#", ...)
        if n == 0 then
            return 0
        end
        local result = math.abs(math.floor(select(1, ...)))
        for i = 2, n do
            local b = math.abs(math.floor(select(i, ...)))
            while b ~= 0 do
                result, b = b, result % b
            end
        end
        return result
    end,
}

local CONSTS = {
    pi = math.pi,
    e = math.exp(1),
    tau = math.pi * 2,
}

local DT_UNIT = { category = "datetime", toBase = 1, offset = 0, display = "__dt__" }
local SECOND_UNIT = { category = "time", toBase = 1, offset = 0, display = "s" }

local function Q(value, unit)
    return { value = value, unit = unit }
end

local function parse_date_string(s)
    local y, mo, d, h, mi, se = s:match("^%s*(%d%d%d%d)%-(%d%d)%-(%d%d)[ T]+(%d%d):(%d%d):(%d%d)%s*$")
    if y == nil then
        y, mo, d, h, mi = s:match("^%s*(%d%d%d%d)%-(%d%d)%-(%d%d)[ T]+(%d%d):(%d%d)%s*$")
        se = "0"
    end
    if y == nil then
        y, mo, d = s:match("^%s*(%d%d%d%d)%-(%d%d)%-(%d%d)%s*$")
        h, mi, se = "0", "0", "0"
    end
    if y == nil then return nil end
    return os.time({
        year = tonumber(y), month = tonumber(mo), day = tonumber(d),
        hour = tonumber(h), min = tonumber(mi), sec = tonumber(se),
    })
end

local function parse_time_string(s)
    local h, mi, se = s:match("^%s*(%d%d?):(%d%d):(%d%d)%s*$")
    if h == nil then
        h, mi = s:match("^%s*(%d%d?):(%d%d)%s*$")
        se = "0"
    end
    if h == nil then return nil end
    local t = os.date("*t")
    t.hour, t.min, t.sec = tonumber(h), tonumber(mi), tonumber(se)
    return os.time(t)
end

local QFUNCS = {
    now = function(args)
        if #args ~= 0 then return nil, "'now' takes no arguments" end
        return Q(os.time(), DT_UNIT)
    end,
    today = function(args)
        if #args ~= 0 then return nil, "'today' takes no arguments" end
        local t = os.date("*t")
        t.hour, t.min, t.sec = 0, 0, 0
        return Q(os.time(t), DT_UNIT)
    end,
    date = function(args)
        if #args ~= 1 or args[1].kind ~= "str" then
            return nil, "date(\"YYYY-MM-DD\")"
        end
        local t = parse_date_string(args[1].value)
        if t == nil then return nil, "bad date" end
        return Q(t, DT_UNIT)
    end,
    datetime = function(args)
        if #args ~= 1 or args[1].kind ~= "str" then
            return nil, "datetime(\"YYYY-MM-DD HH:MM\")"
        end
        local t = parse_date_string(args[1].value)
        if t == nil then return nil, "bad datetime" end
        return Q(t, DT_UNIT)
    end,
    time = function(args)
        if #args ~= 1 or args[1].kind ~= "str" then
            return nil, "time(\"HH:MM\")"
        end
        local t = parse_time_string(args[1].value)
        if t == nil then return nil, "bad time" end
        return Q(t, DT_UNIT)
    end,
}

local function is_dt(q)
    return q.unit ~= nil and q.unit.category == "datetime"
end

local function is_time(q)
    return q.unit ~= nil and q.unit.category == "time"
end

local function is_conversion_keyword(name)
    local l = name:lower()
    return l == "in" or l == "to"
end

local function either_affine(a, b)
    local ao = a.unit and a.unit.offset or 0
    local bo = b.unit and b.unit.offset or 0
    return ao ~= 0 or bo ~= 0
end

local function add(a, b)
    if is_dt(a) and is_time(b) then
        return Q(a.value + b.value * b.unit.toBase, DT_UNIT)
    end
    if is_time(a) and is_dt(b) then
        return Q(b.value + a.value * a.unit.toBase, DT_UNIT)
    end
    if is_dt(a) or is_dt(b) then
        return nil, "unit mismatch"
    end
    if either_affine(a, b) then return nil, "unit mismatch" end
    if a.unit == nil and b.unit == nil then
        return Q(a.value + b.value, nil)
    end
    if a.unit == nil or b.unit == nil or a.unit.category ~= b.unit.category then
        return nil, "unit mismatch"
    end
    local base = a.value * a.unit.toBase + b.value * b.unit.toBase
    return Q(base / a.unit.toBase, a.unit)
end

local function sub(a, b)
    if is_dt(a) and is_dt(b) then
        return Q(a.value - b.value, SECOND_UNIT)
    end
    if is_dt(a) and is_time(b) then
        return Q(a.value - b.value * b.unit.toBase, DT_UNIT)
    end
    if is_dt(a) or is_dt(b) then
        return nil, "unit mismatch"
    end
    if either_affine(a, b) then return nil, "unit mismatch" end
    if a.unit == nil and b.unit == nil then
        return Q(a.value - b.value, nil)
    end
    if a.unit == nil or b.unit == nil or a.unit.category ~= b.unit.category then
        return nil, "unit mismatch"
    end
    local base = a.value * a.unit.toBase - b.value * b.unit.toBase
    return Q(base / a.unit.toBase, a.unit)
end

local function mul(a, b)
    if either_affine(a, b) then return nil, "unit mismatch" end
    if a.unit == nil then
        return Q(a.value * b.value, b.unit)
    end
    if b.unit == nil then
        return Q(a.value * b.value, a.unit)
    end
    -- Compound (e.g. m × s) is not modelled — fall back to a base-unit scalar.
    return Q((a.value * a.unit.toBase) * (b.value * b.unit.toBase), nil)
end

local function div(a, b)
    if either_affine(a, b) then return nil, "unit mismatch" end
    if b.unit == nil then
        return Q(a.value / b.value, a.unit)
    end
    if a.unit ~= nil and a.unit.category == b.unit.category then
        local av = a.value * a.unit.toBase
        local bv = b.value * b.unit.toBase
        return Q(av / bv, nil)
    end
    -- Different categories: produce the base-unit ratio as a scalar.
    local av = (a.unit ~= nil) and (a.value * a.unit.toBase) or a.value
    local bv = b.value * b.unit.toBase
    return Q(av / bv, nil)
end

local function mod_op(a, b)
    if either_affine(a, b) then return nil, "unit mismatch" end
    if a.unit == nil and b.unit == nil then
        return Q(a.value % b.value, nil)
    end
    if a.unit == nil or b.unit == nil or a.unit.category ~= b.unit.category then
        return nil, "unit mismatch"
    end
    local r = (a.value * a.unit.toBase) % (b.value * b.unit.toBase)
    return Q(r / a.unit.toBase, a.unit)
end

local function pow_op(a, b)
    if a.unit ~= nil or b.unit ~= nil then
        return nil, "unit mismatch"
    end
    return Q(a.value ^ b.value, nil)
end

local function convert(q, target)
    if q.unit == nil then
        return nil, "cannot convert scalar"
    end
    if q.unit.category ~= target.category then
        return nil, "cannot convert"
    end
    local base = q.value * q.unit.toBase + q.unit.offset
    return Q((base - target.offset) / target.toBase, target)
end

local parse_expression
local parse_conversion

local function peek(state)
    return state.tokens[state.pos]
end

local function attach_unit_if_present(state, q)
    if q.unit ~= nil then
        return q
    end
    local t = peek(state)
    if t.kind ~= TOKEN_IDENT then
        return q
    end
    if is_conversion_keyword(t.value) then
        return q
    end
    -- Don't consume a function call as a unit suffix (function detected by lparen lookahead).
    if state.tokens[state.pos + 1] ~= nil and state.tokens[state.pos + 1].kind == TOKEN_LPAREN then
        return q
    end
    local u = Units.lookup(t.value)
    if u == nil then
        return nil, "__skip__"
    end
    state.pos = state.pos + 1
    return Q(q.value, u)
end

local function parse_atom(state)
    local t = peek(state)
    if t.kind == TOKEN_NUMBER then
        state.pos = state.pos + 1
        local q, aerr = attach_unit_if_present(state, Q(t.value, nil))
        if aerr ~= nil then return nil, aerr end
        return q
    end
    if t.kind == TOKEN_LPAREN then
        state.pos = state.pos + 1
        local v, err = parse_conversion(state)
        if err ~= nil then return nil, err end
        if peek(state).kind ~= TOKEN_RPAREN then
            return nil, "expected )"
        end
        state.pos = state.pos + 1
        local q, aerr = attach_unit_if_present(state, v)
        if aerr ~= nil then return nil, aerr end
        return q
    end
    if t.kind == TOKEN_IDENT then
        state.pos = state.pos + 1
        if peek(state).kind == TOKEN_LPAREN then
            state.pos = state.pos + 1
            local args = {}
            if peek(state).kind ~= TOKEN_RPAREN then
                while true do
                    local first = peek(state)
                    if first.kind == TOKEN_STR then
                        state.pos = state.pos + 1
                        args[#args + 1] = { kind = "str", value = first.value }
                    else
                        local v, err = parse_conversion(state)
                        if err ~= nil then return nil, err end
                        args[#args + 1] = { kind = "q", value = v }
                    end
                    if peek(state).kind == TOKEN_COMMA then
                        state.pos = state.pos + 1
                    else
                        break
                    end
                end
            end
            if peek(state).kind ~= TOKEN_RPAREN then
                return nil, "expected )"
            end
            state.pos = state.pos + 1
            local lname = t.value:lower()
            local qfn = QFUNCS[lname]
            if qfn ~= nil then
                return qfn(args)
            end
            local fn = FUNCS[lname]
            if fn == nil then
                return nil, "unknown function '" .. t.value .. "'"
            end
            local scalars = {}
            for ai = 1, #args do
                local a = args[ai]
                if a.kind ~= "q" or a.value.unit ~= nil then
                    return nil, "function requires scalar"
                end
                scalars[ai] = a.value.value
            end
            return Q(fn(unpack_fn(scalars)), nil)
        end
        -- Identifier with no parens: variable, constant, or bare unit.
        local var = state.vars[t.value]
        if var ~= nil then
            return var
        end
        local const = CONSTS[t.value:lower()]
        if const ~= nil then
            return Q(const, nil)
        end
        local u = Units.lookup(t.value)
        if u ~= nil then
            return Q(1, u)
        end
        return nil, "__skip__"
    end
    return nil, "unexpected token"
end

local function parse_unary(state)
    local t = peek(state)
    if t.kind == TOKEN_OP and (t.value == "-" or t.value == "+") then
        state.pos = state.pos + 1
        local inner, err = parse_unary(state)
        if err ~= nil then return nil, err end
        if t.value == "-" then
            return Q(-inner.value, inner.unit)
        end
        return inner
    end
    return parse_atom(state)
end

local function parse_factor(state)
    local base, err = parse_unary(state)
    if err ~= nil then return nil, err end
    local t = peek(state)
    if t.kind == TOKEN_OP and t.value == "^" then
        state.pos = state.pos + 1
        local exp, eerr = parse_factor(state)
        if eerr ~= nil then return nil, eerr end
        return pow_op(base, exp)
    end
    return base
end

local function parse_term(state)
    local left, err = parse_factor(state)
    if err ~= nil then return nil, err end
    while true do
        local t = peek(state)
        if t.kind ~= TOKEN_OP then break end
        local op = t.value
        if op ~= "*" and op ~= "/" and op ~= "%" then break end
        state.pos = state.pos + 1
        local right, rerr = parse_factor(state)
        if rerr ~= nil then return nil, rerr end
        local v, merr
        if op == "*" then v, merr = mul(left, right)
        elseif op == "/" then v, merr = div(left, right)
        else v, merr = mod_op(left, right) end
        if merr ~= nil then return nil, merr end
        left = v
    end
    return left
end

parse_expression = function(state)
    local left, err = parse_term(state)
    if err ~= nil then return nil, err end
    while true do
        local t = peek(state)
        if t.kind ~= TOKEN_OP then break end
        local op = t.value
        if op ~= "+" and op ~= "-" then break end
        state.pos = state.pos + 1
        local right, rerr = parse_term(state)
        if rerr ~= nil then return nil, rerr end
        local v, merr
        if op == "+" then v, merr = add(left, right) else v, merr = sub(left, right) end
        if merr ~= nil then return nil, merr end
        left = v
    end
    return left
end

local function continue_term(state, left)
    while true do
        local t = peek(state)
        if t.kind ~= TOKEN_OP then break end
        local op = t.value
        if op ~= "*" and op ~= "/" and op ~= "%" then break end
        state.pos = state.pos + 1
        local right, rerr = parse_factor(state)
        if rerr ~= nil then return nil, rerr end
        local v, merr
        if op == "*" then v, merr = mul(left, right)
        elseif op == "/" then v, merr = div(left, right)
        else v, merr = mod_op(left, right) end
        if merr ~= nil then return nil, merr end
        left = v
    end
    return left
end

local function continue_expression(state, left)
    local v, err = continue_term(state, left)
    if err ~= nil then return nil, err end
    while true do
        local t = peek(state)
        if t.kind ~= TOKEN_OP then break end
        local op = t.value
        if op ~= "+" and op ~= "-" then break end
        state.pos = state.pos + 1
        local right, rerr = parse_term(state)
        if rerr ~= nil then return nil, rerr end
        local nv, merr
        if op == "+" then nv, merr = add(v, right) else nv, merr = sub(v, right) end
        if merr ~= nil then return nil, merr end
        v = nv
    end
    return v
end

parse_conversion = function(state)
    local value, err = parse_expression(state)
    if err ~= nil then return nil, err end
    while true do
        local t = peek(state)
        if t.kind ~= TOKEN_IDENT or not is_conversion_keyword(t.value) then
            break
        end
        state.pos = state.pos + 1
        local target_tok = peek(state)
        if target_tok.kind ~= TOKEN_IDENT then
            return nil, "expected unit after 'in'"
        end
        state.pos = state.pos + 1
        local target = Units.lookup(target_tok.value)
        if target == nil then
            return nil, "__skip__"
        end
        local conv, cerr = convert(value, target)
        if cerr ~= nil then return nil, cerr end
        value, err = continue_expression(state, conv)
        if err ~= nil then return nil, err end
    end
    return value
end

local function trim(s)
    return s:match("^%s*(.-)%s*$")
end

local function strip_comment(line)
    local idx = line:find("#", 1, true)
    if idx == nil then
        return line
    end
    return line:sub(1, idx - 1)
end

local function group_thousands(int_str)
    local sign = ""
    if int_str:sub(1, 1) == "-" then
        sign = "-"
        int_str = int_str:sub(2)
    end
    local len = #int_str
    if len <= 3 then return sign .. int_str end
    local out = {}
    local first = len % 3
    if first == 0 then first = 3 end
    out[1] = int_str:sub(1, first)
    local idx = first + 1
    while idx <= len do
        out[#out + 1] = int_str:sub(idx, idx + 2)
        idx = idx + 3
    end
    return sign .. table.concat(out, ",")
end

local function format_value(v)
    if v ~= v then return "NaN" end
    if v == math.huge then return "∞" end
    if v == -math.huge then return "-∞" end
    if v == math.floor(v) and math.abs(v) < 1e15 then
        return group_thousands(tostring(math.floor(v)))
    end
    local abs = math.abs(v)
    if abs ~= 0 and (abs < 1e-4 or abs >= 1e15) then
        return string.format("%g", v)
    end
    local s = string.format("%.6f", v)
    s = s:gsub("(%.%d-)0+$", "%1"):gsub("%.$", "")
    local int_part, frac = s:match("^(%-?%d+)(%.?%d*)$")
    if int_part == nil then return s end
    return group_thousands(int_part) .. (frac or "")
end

local function format_currency(v)
    if v ~= v then return "NaN" end
    if v == math.huge then return "∞" end
    if v == -math.huge then return "-∞" end
    local s = string.format("%.2f", v)
    local int_part, frac = s:match("^(%-?%d+)(%.%d+)$")
    if int_part == nil then return s end
    return group_thousands(int_part) .. frac
end

local function format_duration_seconds(total)
    local sign = ""
    if total < 0 then
        sign = "-"
        total = -total
    end
    local d = math.floor(total / 86400)
    local h = math.floor((total % 86400) / 3600)
    local m = math.floor((total % 3600) / 60)
    local s = total - math.floor(total / 60) * 60
    local parts = {}
    if d > 0 then parts[#parts + 1] = d .. "d" end
    if h > 0 then parts[#parts + 1] = h .. "h" end
    if m > 0 then parts[#parts + 1] = m .. "m" end
    if s > 0 or #parts == 0 then parts[#parts + 1] = format_value(s) .. "s" end
    return sign .. table.concat(parts, " ")
end

function M.format_quantity(q)
    if q.unit ~= nil and q.unit.category == "datetime" then
        local dt = os.date("*t", q.value)
        local now = os.date("*t")
        if dt.year == now.year and dt.yday == now.yday then
            return os.date("%H:%M:%S", q.value)
        end
        if dt.year == now.year then
            return os.date("%m-%d %H:%M:%S", q.value)
        end
        return os.date("%Y-%m-%d %H:%M:%S", q.value)
    end
    if q.unit == SECOND_UNIT then
        return format_duration_seconds(q.value)
    end
    local s
    if q.unit ~= nil and q.unit.category == "currency" then
        s = format_currency(q.value)
    else
        s = format_value(q.value)
    end
    if q.unit ~= nil then
        return s .. " " .. q.unit.display
    end
    return s
end

function M.eval_lines(lines)
    local vars = {}
    local results = {}
    for i = 1, #lines do
        local line = strip_comment(lines[i])
        local stripped = trim(line)
        if stripped == "" then
            results[i] = nil
        else
            local name, expr = stripped:match("^([%a_][%w_]*)%s*=%s*(.+)$")
            local target = nil
            if name ~= nil then
                target = name
            else
                expr = stripped
            end
            local tokens, terr = tokenize(expr)
            if tokens == nil then
                results[i] = { err = terr }
            else
                local state = { tokens = tokens, pos = 1, vars = vars }
                local value, perr = parse_conversion(state)
                if perr == "__skip__" then
                    results[i] = nil
                elseif perr ~= nil then
                    results[i] = { err = perr }
                elseif state.tokens[state.pos].kind ~= TOKEN_EOF then
                    results[i] = { err = "trailing input" }
                else
                    if target ~= nil then
                        vars[target] = value
                    end
                    results[i] = { quantity = value }
                end
            end
        end
    end
    return results
end

return M
