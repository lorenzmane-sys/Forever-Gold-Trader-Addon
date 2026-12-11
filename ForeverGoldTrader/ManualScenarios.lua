local _, ns = ...

local function numberField(parent, labelText, row, section)
    local y = -34 - (row - 1) * 40
    local label = section:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
    label:SetPoint('TOPLEFT', section, 'TOPLEFT', 14, y)
    label:SetWidth(260)
    label:SetJustifyH('LEFT')
    label:SetText(labelText)
    local edit = CreateFrame('EditBox', nil, section, 'InputBoxTemplate')
    edit:SetSize(150, 26)
    edit:SetPoint('TOPLEFT', section, 'TOPLEFT', 300, y + 4)
    edit:SetAutoFocus(false)
    edit:SetNumeric(true)
    edit:SetMaxLetters(7)
    edit:SetJustifyH('CENTER')
    return edit
end

local function moneyField(section, labelText, row)
    local y = -34 - (row - 1) * 40
    local label = section:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
    label:SetPoint('TOPLEFT', section, 'TOPLEFT', 14, y)
    label:SetWidth(260)
    label:SetJustifyH('LEFT')
    label:SetText(labelText)
    return ns.CreateMoneyInputs(section, 300, y + 4, 55)
end

local function readInteger(field, minimum, maximum)
    local raw = field:GetText()
    if raw == '' then return nil end
    local value = tonumber(raw)
    if not value or value < minimum or value > maximum or value ~= math.floor(value) then return nil end
    return value
end

local function display(result)
    if not result then return 'Rechnung nicht möglich. Werte überschreiten die zulässigen Grenzen.', 'warning' end
    local gain = result.expectedContributionCopper
    local tone = gain > 0 and 'positive' or gain < 0 and 'negative' or 'warning'
    return table.concat({
        'Erwarteter Erlös vor Gebühren: ' .. ns.FormatMoney(result.grossCopper),
        'Gebühren: ' .. ns.FormatMoney(result.feesCopper) .. ' · bekannte Gesamtkosten: ' .. ns.FormatMoney(result.totalCostCopper),
        'Erwarteter Szenariobeitrag: ' .. ns.FormatMoney(gain),
        'Rendite bezogen auf bekannte Gesamtkosten: '
            .. (result.returnPercent and string.format('%.1f%%', result.returnPercent) or 'nicht zutreffend'),
    }, '\n'), tone
end

local function createScenario(title, key, height, labels, calculate, formula)
    local panel = ns.CreatePanel(title, 640, height, key)
    local sectionHeight = #labels * 40 + 34
    local section = ns.CreateSection(panel, 'Manuelle Eingaben · keine Marktdaten', 16, -48, 608, sectionHeight)
    local fields = {}
    for i, spec in ipairs(labels) do
        if spec.money then
            fields[i] = moneyField(section, spec.label, i)
            for unit, edit in ipairs(fields[i]) do edit._fgtField=spec.key..({'G','S','K'})[unit] end
        else
            fields[i] = numberField(panel, spec.label, i, section)
            fields[i]._fgtField=spec.key
        end
    end
    local resultY = 48 + sectionHeight + 10
    local resultSection = ns.CreateSection(panel, 'Ergebnis · Prognose, kein Verkaufsbeleg',
        16, -resultY, 608, 168)
    local resultText = resultSection:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
    resultText:SetPoint('TOPLEFT', resultSection, 'TOPLEFT', 12, -32)
    resultText:SetPoint('TOPRIGHT', resultSection, 'TOPRIGHT', -12, -32)
    resultText:SetJustifyH('LEFT')
    resultText:SetJustifyV('TOP')
    resultText:SetHeight(66)
    resultText:SetWordWrap(true)
    local caveat = resultSection:CreateFontString(nil, 'OVERLAY', 'GameFontDisableSmall')
    caveat:SetPoint('BOTTOMLEFT', resultSection, 'BOTTOMLEFT', 12, 8)
    caveat:SetWidth(580)
    caveat:SetJustifyH('LEFT')
    caveat:SetWordWrap(true)
    caveat:SetText('Absatzwahrscheinlichkeit und Zeit unbekannt. Keine Herstellung oder Spielaktion wird ausgeführt.')
    local advanced = resultSection:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
    advanced:SetPoint('TOPLEFT', resultSection, 'TOPLEFT', 12, -101)
    advanced:SetPoint('TOPRIGHT', resultSection, 'TOPRIGHT', -12, -101)
    advanced:SetHeight(42)
    advanced:SetJustifyH('LEFT')
    advanced:SetJustifyV('TOP')
    advanced:SetWordWrap(true)
    advanced:Hide()
    local advancedButton = CreateFrame('Button', nil, panel, 'UIPanelButtonTemplate')
    advancedButton:SetSize(120, 26)
    advancedButton:SetPoint('BOTTOMLEFT', panel, 'BOTTOMLEFT', 28, 16)
    advancedButton:SetText('Details')
    ns.RegisterAdvancedWidget(advancedButton)
    advancedButton:SetScript('OnClick', function()
        if advanced:IsShown() then advanced:Hide(); advancedButton:SetText('Details')
        else advanced:SetText(formula); advanced:Show(); advancedButton:SetText('Weniger') end
    end)
    ns.AddHelpTooltip(advancedButton, 'Berechnungsweg', formula)
    local run = CreateFrame('Button', nil, panel, 'UIPanelButtonTemplate')
    run:SetSize(180, 28)
    run:SetPoint('BOTTOMRIGHT', panel, 'BOTTOMRIGHT', -28, 16)
    run:SetText('Neu berechnen')
    run:SetScript('OnClick', function()
        local args = {}
        for i, spec in ipairs(labels) do
            if spec.money then
                args[i] = ns.ReadMoneyInputs(fields[i], false)
            else
                args[i] = readInteger(fields[i], spec.minimum, spec.maximum)
            end
            if args[i] == nil then
                ns.SetStatusText(resultText, 'Eingabe fehlt oder ist ungültig. Geldbeträge vollständig in G/S/K eingeben.', 'warning')
                return
            end
        end
        local result = calculate(unpack(args))
        local text, tone = display(result)
        ns.SetStatusText(resultText, text, tone)
    end)
    ns.AddHelpTooltip(run, title, 'Diese Rechnung verwendet ausschließlich die oben manuell eingetragenen Werte.')
    ns.SetPanelOnShow(panel, function() ns.SetStatusText(resultText, 'Manuelle Werte eingeben und berechnen.', 'neutral') end)
    return panel
end

local craft = createScenario('FGT · Herstellung', 'crafting', 640, {
    {key='materials',label='Materialkosten gesamt für diese Route', money=true},
    {key='recipe',label='Rezeptkaufpreis', money=true},
    {key='other',label='Weitere bekannte Kosten gesamt', money=true},
    {key='sale',label='Manueller Verkaufspreis je Ausgabe', money=true},
    {key='outputs',label='Ausgaben je Herstellung', minimum=1, maximum=999999},
    {key='crafts',label='Anzahl der Herstellungsdurchläufe', minimum=1, maximum=999999},
    {key='fee',label='Angenommene Verkaufsgebühr (%)', minimum=0, maximum=100},
}, function(materials, recipe, other, sale, output, crafts, fee)
    return ns.CalculateCraftingScenario(materials, recipe, other, sale, output, crafts, fee)
end, 'Nettoerlös = Stückzahl × (Verkaufspreis − je Ausgabe gerundete Gebühr).\nSzenariobeitrag = Nettoerlös − Materialkosten − Rezeptpreis − weitere bekannte Kosten.')

local disenchant = createScenario('FGT · Entzauberung', 'disenchant', 520, {
    {key='purchase',label='Einkaufspreis je Gegenstand', money=true},
    {key='material',label='Erwarteter Materialwert je Entzauberung', money=true},
    {key='other',label='Weitere bekannte Kosten gesamt', money=true},
    {key='quantity',label='Anzahl der Gegenstände', minimum=1, maximum=999999},
    {key='fee',label='Angenommene Verkaufsgebühr (%)', minimum=0, maximum=100},
}, function(purchase, materialValue, other, quantity, fee)
    return ns.CalculateDisenchantScenario(purchase, quantity, materialValue, other, fee)
end, 'Erwarteter Materialerlös = manueller Materialwert je Gegenstand × Anzahl.\nErwarteter Szenariobeitrag = erwarteter Erlös nach Gebühren − Einkaufskosten − weitere bekannte Kosten. Verlustwahrscheinlichkeit bleibt unbekannt.')

function ns.ShowCraftingCalculator()
    if not ns.IsCombatLocked() then craft:Show() end
end

function ns.ShowDisenchantCalculator()
    if not ns.IsCombatLocked() then disenchant:Show() end
end
