local _, ns = ...
function ns.FormatMoney(copper)
    if type(copper) ~= 'number' or copper ~= copper or math.abs(copper) > 9007199254740991 or copper ~= math.floor(copper) then
        return 'Unbekannt'
    end
    local sign = copper < 0 and '-' or ''
    local n = math.abs(copper)
    return sign .. string.format('|cffd4af37%dG|r |cffc0c0c0%02dS|r |cffb87333%02dK|r', math.floor(n / 10000), math.floor(n / 100) % 100, n % 100)
end
