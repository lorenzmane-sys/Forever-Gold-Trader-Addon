local _, ns = ...
local panel = ns.CreatePanel('Forever Gold Trader · Handelsbewertung', 640, 800, 'trade-preview')

local entryArea = ns.CreateSection(panel, 'Artikel & Kapitalrahmen', 16, -48, 608, 250)
local scenarioArea = ns.CreateSection(panel, 'Manuelle Szenarioannahmen · keine Marktdaten', 16, -308, 608, 190)
local itemArea = ns.CreateSection(panel, 'Artikelkontext', 16, -508, 608, 80)

local fields = {}
local fieldNames = {
    'Artikel-ID', 'Einkaufslimit je Stück', 'Maximale Stückzahl',
    'Artikelbudget', 'Einzuhaltende Goldreserve', 'Kapitalbindung dieses Artikels', 'Verkaufspreis je Stück',
    'Bekannte Zusatzkosten je Stück', 'Verkaufsgebühr (%)', 'Mindest-Rendite (%)',
}
local moneyFields = {[2]=true,[4]=true,[5]=true,[6]=true,[7]=true,[8]=true}
for i, name in ipairs(fieldNames) do
    local manual = i >= 7
    local parent = manual and scenarioArea or entryArea
    local row = manual and (i - 6) or i
    local y = -31 - (row - 1) * 31
    local label = parent:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
    label:SetPoint('TOPLEFT', parent, 'TOPLEFT', 12, y)
    label:SetWidth(232)
    label:SetJustifyH('LEFT')
    label:SetText(name)
    fields[i] = {}
    if moneyFields[i] then
        fields[i] = ns.CreateMoneyInputs(parent, 255, y + 5, 55)
    else
        local edit = CreateFrame('EditBox', nil, parent, 'InputBoxTemplate')
        edit:SetSize(180, 24)
        edit:SetPoint('TOPLEFT', parent, 'TOPLEFT', 255, y + 5)
        edit:SetAutoFocus(false)
        edit:SetNumeric(true)
        edit:SetJustifyH('CENTER')
        edit:SetMaxLetters(i == 1 and 9 or 4)
        fields[i][1] = edit
    end
    fields[i][1]._fgtField='quick_'..i
end

local itemIcon = itemArea:CreateTexture(nil, 'ARTWORK')
itemIcon:SetSize(28, 28)
itemIcon:SetPoint('TOPLEFT', itemArea, 'TOPLEFT', 12, -32)
local iconPlaceholder=itemArea:CreateFontString(nil,'OVERLAY','GameFontNormalLarge')
iconPlaceholder:SetPoint('CENTER',itemIcon,'CENTER')
iconPlaceholder:SetText('?')
iconPlaceholder:SetTextColor(0.72,0.70,0.64)
local itemName = itemArea:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
itemName:SetPoint('TOPLEFT', itemIcon, 'TOPRIGHT', 10, -2)
itemName:SetWidth(520)
itemName:SetHeight(26)
itemName:SetJustifyH('LEFT')
itemName:SetWordWrap(true)
local market = itemArea:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
market:SetPoint('TOPLEFT', itemIcon, 'BOTTOMLEFT', 0, -4)
market:SetWidth(420)
market:SetJustifyH('LEFT')
market:SetWordWrap(true)
local sourceStatus = itemArea:CreateFontString(nil, 'OVERLAY', 'GameFontDisableSmall')
sourceStatus:SetPoint('BOTTOMRIGHT', itemArea, 'BOTTOMRIGHT', -12, 9)
sourceStatus:SetText('Preisquelle nicht freigegeben')

local statusArea = ns.CreateSection(panel, 'Ergebnis · unverbindliche Rechenprobe', 16, -598, 608, 120)
local status = statusArea:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightLarge')
status:SetPoint('TOPLEFT', statusArea, 'TOPLEFT', 12, -30)
status:SetPoint('TOPRIGHT', statusArea, 'TOPRIGHT', -12, -30)
status:SetJustifyH('LEFT')
status:SetJustifyV('TOP')
status:SetWordWrap(true)
status:SetHeight(34)
local statusDetails = statusArea:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
statusDetails:SetPoint('TOPLEFT', statusArea, 'TOPLEFT', 12, -64)
statusDetails:SetPoint('TOPRIGHT', statusArea, 'TOPRIGHT', -12, -64)
statusDetails:SetJustifyH('LEFT')
statusDetails:SetJustifyV('TOP')
statusDetails:SetWordWrap(true)
statusDetails:SetHeight(38)
statusDetails:Hide()
local detailsButton = CreateFrame('Button', nil, statusArea, 'UIPanelButtonTemplate')
detailsButton:SetSize(92, 22)
detailsButton:SetPoint('BOTTOMRIGHT', statusArea, 'BOTTOMRIGHT', -12, 6)
detailsButton:SetText('Details')
detailsButton:Show()
detailsButton:SetScript('OnClick', function()
    if statusDetails:IsShown() then
        statusDetails:Hide()
        detailsButton:SetText('Details')
    else
        statusDetails:Show()
        detailsButton:SetText('Weniger')
    end
end)
local caveat = statusArea:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
caveat:SetPoint('BOTTOMLEFT', statusArea, 'BOTTOMLEFT', 12, 7)
caveat:SetWidth(470)
caveat:SetWordWrap(true)
ns.SetStatusText(caveat, 'Kauf gesperrt · Bindungen, Kautionen und Verkaufswahrscheinlichkeit unbekannt.', 'warning')

local load = CreateFrame('Button', nil, panel, 'UIPanelButtonTemplate')
load:SetSize(190, 27)
load:SetPoint('BOTTOMLEFT', panel, 'BOTTOMLEFT', 32, 24)
load:SetText('Profil laden')

local calculate = CreateFrame('Button', nil, panel, 'UIPanelButtonTemplate')
calculate:SetSize(250, 27)
calculate:SetPoint('BOTTOMRIGHT', panel, 'BOTTOMRIGHT', -32, 24)
calculate:SetText('Profil speichern & berechnen')

local function optionalInteger(field, maximum)
    local raw = field:GetText()
    if raw == '' then return nil, 'empty' end
    local value = tonumber(raw)
    if not value or value < 0 or value > maximum or value ~= math.floor(value) then
        return nil, 'invalid'
    end
    return value
end

local function readOptionalMoney(row)
    return ns.ReadMoneyInputs(row, true)
end

local function updateItem()
    itemName:SetText('Artikel-ID eingeben')
    market:SetText('Preise und Annahmen bleiben lokal; fehlende Werte werden nicht ergänzt.')
    itemIcon:SetTexture(nil)
    iconPlaceholder:Show()
    local id = tonumber(fields[1][1]:GetText())
    if not id or id < 1 or id ~= math.floor(id) then return end

    local name, texture = ns.GetItemInfo(id)
    itemName:SetText(name or ('Artikel #' .. id .. ' · Name im Client noch nicht verfügbar'))
    if texture then itemIcon:SetTexture(texture); iconPlaceholder:Hide() end

    local salePrice, saleState = readOptionalMoney(fields[7])
    if saleState == 'invalid' then
        market:SetText('Verkaufspreis unvollständig – bitte Gold, Silber und Kupfer eingeben.')
        return
    end
    if salePrice then
        market:SetText('Manuelle Annahme: Verkaufspreis ' .. ns.FormatMoney(salePrice)
            .. ' · keine bestätigte Marktbeobachtung und keine Verkaufswahrscheinlichkeit.')
        return
    end
    market:SetText('Kein manueller Verkaufspreis. Drittanbieter-Preisquellen bleiben bis zur Freigabe gesperrt.')
end

fields[1][1]:SetScript('OnTextChanged', function()
    for i=2,10 do
        if moneyFields[i] then
            for _, edit in ipairs(fields[i]) do edit:SetText('') end
        else
            fields[i][1]:SetText('')
        end
    end
    updateItem()
end)
for _, edit in ipairs(fields[7]) do edit:SetScript('OnTextChanged', updateItem) end
local info = CreateFrame('Frame')
ns.RegisterEvent(info,'GET_ITEM_INFO_RECEIVED')
info:SetScript('OnEvent', function(_, _, id)
    if panel:IsShown() and id == tonumber(fields[1][1]:GetText()) then updateItem() end
end)

ns.AddHelpTooltip(itemArea, 'Artikelinformationen', function()
    local id = tonumber(fields[1][1]:GetText())
    local name = id and ns.GetItemInfo(id) or nil
    local manualPrice = ns.ReadMoneyInputs(fields[7], true)
    return 'Name: ' .. (name or 'im Client nicht verfügbar')
        .. '\nPreis: ' .. (manualPrice and ns.FormatMoney(manualPrice) .. ' (manuelle Annahme)' or 'nicht angegeben')
        .. '\nDatenqualität: keine verifizierte Marktbeobachtung; Quelle bleibt nicht freigegeben.'
end)
ns.AddHelpTooltip(fields[6][1], 'Artikelkapitalbindung',
    'Bereits in diesen Artikel gebundenes Kapital manuell eintragen. 0 ausdrücklich eingeben, wenn keine Bindung besteht; leer blockiert die Kapitalrechnung.')
ns.AddHelpTooltip(fields[7][1], 'Manueller Verkaufspreis',
    'Wert aus einer selbst geprüften Quelle eintragen. Das Addon behandelt ihn nur als Szenarioannahme.')
ns.AddHelpTooltip(fields[8][1], 'Bekannte Zusatzkosten',
    'Bekannte Kosten je Stück eintragen. Leer oder unvollständig bedeutet: keine Nettorechnung.')
ns.AddHelpTooltip(fields[9][1], 'Verkaufsgebühr',
    'Nur die selbst verifizierte oder ausdrücklich angenommene Prozentgebühr eintragen.')
ns.AddHelpTooltip(fields[10][1], 'Mindest-Rendite',
    'Optionaler Renditezielwert für die rechnerische Kaufpreisgrenze. Ohne Wert bleibt sie unbekannt.')
ns.AddHelpTooltip(statusArea, 'Rechenprobe',
    'Kein automatischer Kauf, Verkauf oder AH-Zugriff. Kautionen, Kapitalbindung und Verkaufswahrscheinlichkeit sind nicht enthalten.')

local function recalculate()
    updateItem()
    local id = tonumber(fields[1][1]:GetText())
    local limit = ns.ReadMoneyInputs(fields[2], false)
    local quantity = tonumber(fields[3][1]:GetText())
    local itemBudget = ns.ReadMoneyInputs(fields[4], false)
    local reserve = ns.ReadMoneyInputs(fields[5], false)
    if not id or id < 1 or id ~= math.floor(id) or not limit or limit == 0
        or not quantity or quantity < 1 or quantity ~= math.floor(quantity)
        or not itemBudget or not reserve then
        ns.SetStatusText(status, 'Bitte Artikel-ID, Einkaufslimit, Stückzahl, Budget und Reserve vollständig eingeben.', 'warning')
        return
    end

    local articleExposure = ns.ReadMoneyInputs(fields[6], false)
    if articleExposure == nil then
        ns.SetStatusText(status, 'Artikelkapitalbindung fehlt oder ist unvollständig. Betrag angeben oder 0 ausdrücklich bestätigen.', 'warning')
        return
    end
    local salePrice, saleState = readOptionalMoney(fields[7])
    local otherCost, costState = readOptionalMoney(fields[8])
    local feePercent, feeState = optionalInteger(fields[9][1], 100)
    local minimumReturn, returnState = optionalInteger(fields[10][1], 10000)
    local manualEntered = saleState ~= 'empty' or costState ~= 'empty'
        or feeState ~= 'empty' or returnState ~= 'empty'
    if manualEntered and (saleState ~= nil or costState ~= nil or feeState ~= nil or returnState == 'invalid'
        or not salePrice or not otherCost or feePercent == nil) then
        ns.SetStatusText(status, 'Manuelles Szenario unvollständig: Verkaufspreis, Zusatzkosten und Gebühr vollständig eingeben; Renditeziel ist optional.', 'warning')
        return
    end

    local optional = {}
    if manualEntered then
        optional.salePrice, optional.otherCost = salePrice, otherCost
        optional.feePercent, optional.minimumReturnPercent = feePercent, minimumReturn
    end
    if not ns.SaveProfile(id, {limit=limit,quantity=quantity,budget=itemBudget,reserve=reserve,
            itemExposure=articleExposure,salePrice=optional.salePrice,otherCost=optional.otherCost,
            feePercent=optional.feePercent,minimumReturnPercent=optional.minimumReturnPercent}) then
        ns.SetStatusText(status, 'Profil konnte nicht gespeichert werden.', 'warning')
        return
    end

    local cash = ns.GetMoney()
    local b = ns.settings.budget
    local capital=ns.CapitalAvailability(cash,math.max(b.reserve,reserve),b.crafting,b.trading,b.committed)
    local ceiling=capital and capital.available or nil
    if ceiling == nil then ns.SetStatusText(status, 'Verfügbares Budget unbekannt.', 'warning'); return end
    local itemCap = ns.ItemCapitalLimit(cash, b.percent, b.cap, articleExposure)
    if itemCap == nil then ns.SetStatusText(status, 'Artikel-Kapitalgrenze unbekannt.', 'warning'); return end
    local available = math.min(itemBudget, ceiling, itemCap)

    if manualEntered then
        local result = ns.RunDiagnostic('manual_trade', function()
            return ns.CalculateManualTrade(salePrice, feePercent, otherCost, limit,
                quantity, available, minimumReturn)
        end)
        if not result then ns.SetStatusText(status, 'Manuelle Rechenprobe nicht möglich: ungültige oder zu große Werte.', 'warning'); return end
        local details = {
            'Budget ' .. ns.FormatMoney(available) .. ' · Einkaufslimit ' .. ns.FormatMoney(limit),
            'Verkaufsannahme ' .. ns.FormatMoney(salePrice) .. ' − Gebühr ' .. ns.FormatMoney(result.feePerUnit)
                .. ' − Zusatzkosten ' .. ns.FormatMoney(otherCost) .. ' − Einkaufslimit ' .. ns.FormatMoney(limit)
                .. ' = Nettobeitrag je Stück ' .. ns.FormatMoney(result.unitContribution),
            'Kaufpreisgrenze ' .. (result.maximumPurchasePrice and ns.FormatMoney(result.maximumPurchasePrice) or 'unbekannt')
                .. (minimumReturn and (' · Renditeziel ' .. minimumReturn .. '%') or ' · Renditeziel fehlt'),
        }
        local tone = result.unitContribution > 0 and 'positive'
            or result.unitContribution < 0 and 'negative' or 'neutral'
        if result.plannedQuantity > 0 then
            ns.SetStatusText(status, 'Szenariobeitrag: ' .. ns.FormatMoney(result.totalContribution)
                .. ' · Rendite ' .. (result.returnPercent and (string.format('%.1f', result.returnPercent) .. '%') or 'unbekannt'), tone)
        else
            ns.SetStatusText(status, 'Keine finanzierbare Menge · Nettobeitrag unbekannt', 'neutral')
        end
        statusDetails:SetText(table.concat(details, '\n'))
        statusDetails:Hide()
        detailsButton:SetText('Details')
        return
    end

    ns.SetStatusText(status, 'Nettobeitrag unbekannt · Verkaufsdaten fehlen', 'neutral')
    statusDetails:SetText('Budget ' .. ns.FormatMoney(available) .. ' · Einkaufslimit '
        .. ns.FormatMoney(limit) .. ' · Kaufpreisgrenze unbekannt. Für eine Nettorechnung Preis, Zusatzkosten und Gebühr manuell ergänzen.')
    statusDetails:Hide()
    detailsButton:SetText('Details')
end
calculate:SetScript('OnClick', recalculate)

local function loadProfile()
    local id = tonumber(fields[1][1]:GetText())
    local profile = ns.LoadProfile(id)
    if not profile then ns.SetStatusText(status, 'Kein gespeichertes Profil für diese Artikel-ID.', 'warning'); return end
    ns.WriteMoneyInputs(fields[2], profile.limit)
    fields[3][1]:SetText(tostring(profile.quantity))
    ns.WriteMoneyInputs(fields[4], profile.budget)
    ns.WriteMoneyInputs(fields[5], profile.reserve)
    if profile.itemExposure~=nil then ns.WriteMoneyInputs(fields[6],profile.itemExposure)
    else for _,edit in ipairs(fields[6]) do edit:SetText('') end end
    if profile.salePrice then ns.WriteMoneyInputs(fields[7], profile.salePrice)
    else for _, edit in ipairs(fields[7]) do edit:SetText('') end end
    if profile.otherCost then ns.WriteMoneyInputs(fields[8], profile.otherCost)
    else for _, edit in ipairs(fields[8]) do edit:SetText('') end end
    fields[9][1]:SetText(profile.feePercent ~= nil and tostring(profile.feePercent) or '')
    fields[10][1]:SetText(profile.minimumReturnPercent ~= nil and tostring(profile.minimumReturnPercent) or '')
    updateItem()
    ns.SetStatusText(status, 'Lokales Profil geladen. Werte vor jeder Nutzung prüfen; keine Spielaktion ausgeführt.', 'neutral')
end

load:SetScript('OnClick', loadProfile)
function ns.ShowQuickBuy(id)
    if ns.IsCombatLocked() then return end
    panel:Show()
    if id then fields[1][1]:SetText(tostring(id)); loadProfile() end
    updateItem()
end

local events = CreateFrame('Frame')
ns.RegisterEvent(events,'PLAYER_REGEN_DISABLED')
ns.RegisterEvent(events,'AUCTION_HOUSE_CLOSED')
events:SetScript('OnEvent', function() panel:Hide() end)
