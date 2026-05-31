local currency = require("calc.currency")

local M = {}

local function U(category, toBase, display, offset)
    return {
        category = category,
        toBase = toBase,
        offset = offset or 0,
        display = display,
    }
end

local TABLE = {
    -- length (base: meter)
    mm     = U("length", 0.001,    "mm"),
    cm     = U("length", 0.01,     "cm"),
    m      = U("length", 1.0,      "m"),
    km     = U("length", 1000.0,   "km"),
    inch   = U("length", 0.0254,   "in"),
    inches = U("length", 0.0254,   "in"),
    ft     = U("length", 0.3048,   "ft"),
    foot   = U("length", 0.3048,   "ft"),
    feet   = U("length", 0.3048,   "ft"),
    yd     = U("length", 0.9144,   "yd"),
    yard   = U("length", 0.9144,   "yd"),
    yards  = U("length", 0.9144,   "yd"),
    mi     = U("length", 1609.344, "mi"),
    mile   = U("length", 1609.344, "mi"),
    miles  = U("length", 1609.344, "mi"),

    -- mass (base: kilogram)
    mg  = U("mass", 0.000001,       "mg"),
    g   = U("mass", 0.001,          "g"),
    kg  = U("mass", 1.0,            "kg"),
    t   = U("mass", 1000.0,         "t"),
    oz  = U("mass", 0.028349523125, "oz"),
    lb  = U("mass", 0.45359237,     "lb"),
    lbs = U("mass", 0.45359237,     "lb"),

    -- time (base: second)
    ms      = U("time", 0.001,    "ms"),
    s       = U("time", 1.0,      "s"),
    sec     = U("time", 1.0,      "s"),
    secs    = U("time", 1.0,      "s"),
    second  = U("time", 1.0,      "s"),
    seconds = U("time", 1.0,      "s"),
    min     = U("time", 60.0,     "min"),
    mins    = U("time", 60.0,     "min"),
    minute  = U("time", 60.0,     "min"),
    minutes = U("time", 60.0,     "min"),
    h       = U("time", 3600.0,   "h"),
    hr      = U("time", 3600.0,   "h"),
    hour    = U("time", 3600.0,   "h"),
    hours   = U("time", 3600.0,   "h"),
    day     = U("time", 86400.0,  "day"),
    days    = U("time", 86400.0,  "day"),
    week    = U("time", 604800.0, "wk"),
    weeks   = U("time", 604800.0, "wk"),

    -- temperature (base: Kelvin). base = value * toBase + offset.
    k          = U("temperature", 1.0,       "K"),
    kelvin     = U("temperature", 1.0,       "K"),
    c          = U("temperature", 1.0,       "°C", 273.15),
    celsius    = U("temperature", 1.0,       "°C", 273.15),
    celcius    = U("temperature", 1.0,       "°C", 273.15),
    f          = U("temperature", 5.0 / 9.0, "°F", 273.15 - 32.0 * 5.0 / 9.0),
    fahrenheit = U("temperature", 5.0 / 9.0, "°F", 273.15 - 32.0 * 5.0 / 9.0),
    farenheit  = U("temperature", 5.0 / 9.0, "°F", 273.15 - 32.0 * 5.0 / 9.0),
}

local CURRENCY_ALIASES = {
    dollar  = "USD",
    dollars = "USD",
    euro    = "EUR",
    euros   = "EUR",
    pound   = "GBP",
    pounds  = "GBP",
    yen     = "JPY",
    rupee   = "INR",
    rupees  = "INR",
    ruble   = "RUB",
    rubles  = "RUB",
}

function M.lookup(name)
    local lower = name:lower()
    local u = TABLE[lower]
    if u ~= nil then
        return u
    end
    local code = CURRENCY_ALIASES[name] or CURRENCY_ALIASES[lower] or name:upper()
    local rate = currency.rate(code)
    if rate ~= nil then
        return U("currency", 1.0 / rate, code)
    end
    return nil
end

return M
