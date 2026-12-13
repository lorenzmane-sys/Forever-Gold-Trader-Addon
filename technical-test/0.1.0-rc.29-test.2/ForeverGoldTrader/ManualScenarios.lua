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
    local tone = gain > 0 and 'positive' or gain < 0 and 'negative' or 'neutral'
    local breakdown=result.costBreakdown or {}
    local costLine=result.kind=='crafting'
        and ('Materialien '..ns.FormatMoney(breakdown.materials)..' + Rezept '
            ..ns.FormatMoney(breakdown.recipe)..' + Zusatz '
            ..ns.FormatMoney(breakdown.other)..' = bekannte Gesamtkosten '
            ..ns.FormatMoney(result.totalCostCopper))
        or ('Einkauf '..ns.FormatMoney(breakdown.purchase)..' + Zusatz '
            ..ns.FormatMoney(breakdown.other)..' = bekannte Gesamtkosten '
            ..ns.FormatMoney(result.totalCostCopper))
    local details = table.concat({
        'Erwarteter Erlös vor Gebühren: ' .. ns.FormatMoney(result.grossCopper),
        costLine,
        'Nettoerlös: ' .. ns.FormatMoney(result.grossCopper) .. ' − Gebühr '
            .. ns.FormatMoney(result.feesCopper) .. ' = ' .. ns.FormatMoney(result.netProceedsCopper),
        'Erwarteter Beitrag: Nettoerlös ' .. ns.FormatMoney(result.netProceedsCopper)
            .. ' − Kosten ' .. ns.FormatMoney(result.totalCostCopper) .. ' = ' .. ns.FormatMoney(gain),
        'Rendite bezogen auf bekannte Gesamtkosten: '
            .. (result.returnPercent and string.format('%.1f%%', result.returnPercent) or 'nicht zutreffend'),
    }, '\n')
    return 'Erwarteter Szenariobeitrag: ' .. ns.FormatMoney(gain), tone, details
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
        16, -resultY, 608, 196)
    local resultText = resultSection:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightLarge')
    resultText:SetPoint('TOPLEFT', resultSection, 'TOPLEFT', 12, -32)
    resultText:SetPoint('TOPRIGHT', resultSection, 'TOPRIGHT', -12, -32)
    resultText:SetJustifyH('LEFT')
    resultText:SetJustifyV('TOP')
    resultText:SetHeight(48)
    resultText:SetWordWrap(true)
    local caveat = resultSection:CreateFontString(nil, 'OVERLAY', 'GameFontDisableSmall')
    caveat:SetPoint('BOTTOMLEFT', resultSection, 'BOTTOMLEFT', 12, 8)
    caveat:SetWidth(580)
    caveat:SetJustifyH('LEFT')
    caveat:SetWordWrap(true)
    caveat:SetText('Absatzwahrscheinlichkeit und Zeit unbekannt. Keine Herstellung oder Spielaktion wird ausgeführt.')
    local advanced = resultSection:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
    advanced:SetPoint('TOPLEFT', resultSection, 'TOPLEFT', 12, -121)
    advanced:SetPoint('TOPRIGHT', resultSection, 'TOPRIGHT', -12, -121)
    advanced:SetHeight(78)
    advanced:SetJustifyH('LEFT')
    advanced:SetJustifyV('TOP')
    advanced:SetWordWrap(true)
    advanced:Hide()
    local advancedButton = CreateFrame('Button', nil, panel, 'UIPanelButtonTemplate')
    advancedButton:SetSize(120, 26)
    advancedButton:SetPoint('BOTTOMLEFT', panel, 'BOTTOMLEFT', 28, 16)
    advancedButton:SetText('Details')
    advancedButton:Show()
    advancedButton:SetScript('OnClick', function()
        if advanced:IsShown() then advanced:Hide(); advancedButton:SetText('Details')
        else advanced:Show(); advancedButton:SetText('Weniger') end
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
                ns.SetStatusText(resultText, 'Eingabe fehlt oder ist ungültig.', 'warning')
                advanced:SetText(formula .. '\nGeldbeträge vollständig in G/S/K eingeben.')
                return
            end
        end
        local checked = ns.RunDiagnostic(key == 'crafting' and 'crafting' or 'disenchant',
            function() return calculate(unpack(args)) end)
        local text, tone, details = display(checked)
        ns.SetStatusText(resultText, text, tone)
        advanced:SetText(formula .. '\n' .. (details or 'Berechnung mit den eingegebenen Werten nicht möglich.'))
        advanced:Hide()
        advancedButton:SetText('Details')
    end)
    ns.AddHelpTooltip(run, title, 'Diese Rechnung verwendet ausschließlich die oben manuell eingetragenen Werte.')
    ns.SetPanelOnShow(panel, function() ns.SetStatusText(resultText, 'Manuelle Werte eingeben und berechnen.', 'neutral') end)
    return panel
end

local craft = createScenario('Forever Gold Trader · Herstellung', 'crafting', 640, {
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

local disenchant = createScenario('Forever Gold Trader · Entzauberung', 'disenchant', 520, {
    {key='purchase',label='Einkaufspreis je Gegenstand', money=true},
    {key='material',label='Erwarteter Materialwert je Entzauberung', money=true},
    {key='other',label='Weitere bekannte Kosten gesamt', money=true},
    {key='quantity',label='Anzahl der Gegenstände', minimum=1, maximum=999999},
    {key='fee',label='Angenommene Verkaufsgebühr (%)', minimum=0, maximum=100},
}, function(purchase, materialValue, other, quantity, fee)
    return ns.CalculateDisenchantScenario(purchase, quantity, materialValue, other, fee)
end, 'Erwarteter Materialerlös = manueller Materialwert je Gegenstand × Anzahl.\nErwarteter Szenariobeitrag = erwarteter Erlös nach Gebühren − Einkaufskosten − weitere bekannte Kosten. Verlustwahrscheinlichkeit bleibt unbekannt.')

function ns.ShowCraftingCalculator()
    if not ns.IsCombatLocked() then ns.RunDiagnostic('crafting', function() craft:Show(); return true end) end
end

function ns.ShowDisenchantCalculator()
    if not ns.IsCombatLocked() then ns.RunDiagnostic('disenchant', function() disenchant:Show(); return true end) end
end

local comparePanel = ns.CreatePanel('Forever Gold Trader · Verkaufsvergleich', 640, 720, 'disposition')
local compareSection = ns.CreateSection(comparePanel, 'Manuelle Preise · keine Marktdaten',
    16, -48, 608, 458)
local compareSpecs = {
    {key='purchase',label='Bekannter Einkaufspreis je Gegenstand',money=true},
    {key='quantity',label='Verglichene Gegenstandsmenge',minimum=1,maximum=999999},
    {key='vendor',label='NPC-Verkaufspreis je Gegenstand',money=true,optional=true},
    {key='auction',label='AH-Verkaufspreis je Gegenstand',money=true,optional=true},
    {key='auction_fee',label='AH-Gebühr (%)',minimum=0,maximum=100,optional=true},
    {key='auction_extra',label='AH-Zusatzkosten gesamt',money=true,optional=true},
    {key='auction_wait',label='AH-Wartezeit in Tagen (optional)',minimum=0,maximum=3650,optional=true},
    {key='materials',label='Entzauberung · erwarteter Materialwert je Stück',money=true,optional=true},
    {key='disenchant_fee',label='Materialverkaufsgebühr (%)',minimum=0,maximum=100,optional=true},
    {key='disenchant_extra',label='Entzauberung · Zusatzkosten gesamt',money=true,optional=true},
    {key='disenchant_wait',label='Materialverkauf · Wartezeit in Tagen',minimum=0,maximum=3650,optional=true},
}
local compareFields = {}
for i,spec in ipairs(compareSpecs) do
    if spec.money then compareFields[spec.key]=moneyField(compareSection,spec.label,i)
    else compareFields[spec.key]=numberField(compareSection,spec.label,i,compareSection) end
    if spec.money then
        for unit,edit in ipairs(compareFields[spec.key]) do
            edit._fgtField='compare_'..spec.key..({'G','S','K'})[unit]
        end
    else compareFields[spec.key]._fgtField='compare_'..spec.key end
end
local compareResult = ns.CreateSection(comparePanel,'Ergebnis · Erwartungswert, kein garantierter Gewinn',
    16,-520,608,166)
local comparisonHint=compareResult:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
comparisonHint:SetPoint('TOPLEFT',compareResult,'TOPLEFT',12,-28)
comparisonHint:SetWidth(580)
comparisonHint:SetText('Preise und bekannte Zusatzkosten manuell erfassen. Nicht eingegebene Verkaufswege bleiben unbekannt; Risiken werden nicht als niedrig eingestuft.')
comparisonHint:SetWordWrap(true)
local routeLines={}
for i=1,3 do
    routeLines[i]=compareResult:CreateFontString(nil,'OVERLAY','GameFontHighlight')
    routeLines[i]:SetPoint('TOPLEFT',compareResult,'TOPLEFT',12,-58-(i-1)*30)
    routeLines[i]:SetWidth(580)
    routeLines[i]:SetJustifyH('LEFT')
    routeLines[i]:SetWordWrap(true)
end
local calculateComparison=CreateFrame('Button',nil,comparePanel,'UIPanelButtonTemplate')
calculateComparison:SetSize(190,28)
calculateComparison:SetPoint('BOTTOMRIGHT',comparePanel,'BOTTOMRIGHT',-28,16)
calculateComparison:SetText('Verkaufswege vergleichen')
local function optionalIntegerField(field,maximum)
    local raw=field:GetText()
    if raw=='' then return nil,'empty' end
    local value=readInteger(field,0,maximum)
    if value==nil then return nil,'invalid' end
    return value,nil
end
local function optionalRouteMoney(key)
    return ns.ReadMoneyInputs(compareFields[key],true)
end
calculateComparison:SetScript('OnClick',function()
    local purchase=ns.ReadMoneyInputs(compareFields.purchase,false)
    local quantity=readInteger(compareFields.quantity,1,999999)
    if purchase==nil or quantity==nil then
        ns.SetStatusText(routeLines[1],'Einkaufspreis und Menge bitte vollständig eingeben.','warning')
        return
    end
    local vendor,vendorState=optionalRouteMoney('vendor')
    local auction,auctionState=optionalRouteMoney('auction')
    local auctionFee,auctionFeeState=optionalIntegerField(compareFields.auction_fee,100)
    local auctionExtra,auctionExtraState=optionalRouteMoney('auction_extra')
    local auctionWait,auctionWaitState=optionalIntegerField(compareFields.auction_wait,3650)
    local materials,materialState=optionalRouteMoney('materials')
    local disenchantFee,disenchantFeeState=optionalIntegerField(compareFields.disenchant_fee,100)
    local disenchantExtra,disenchantExtraState=optionalRouteMoney('disenchant_extra')
    local disenchantWait,disenchantWaitState=optionalIntegerField(compareFields.disenchant_wait,3650)
    local function routeComplete(price,state,fee,feeState,extra,extraState,wait,waitState)
        if state=='empty' then
            return feeState=='empty' and extraState=='empty' and waitState=='empty'
        end
        return state~='invalid' and fee~=nil and feeState~='invalid'
            and extra~=nil and extraState~='invalid' and waitState~='invalid'
    end
    if vendorState=='invalid'
        or not routeComplete(auction,auctionState,auctionFee,auctionFeeState,auctionExtra,auctionExtraState,auctionWait,auctionWaitState)
        or not routeComplete(materials,materialState,disenchantFee,disenchantFeeState,disenchantExtra,disenchantExtraState,disenchantWait,disenchantWaitState) then
        ns.SetStatusText(routeLines[1],'Ein eingegebener Handelsweg ist unvollständig. Fehlende Preise nicht als 0 eintragen.','warning')
        return
    end
    if auctionState=='empty' then auction,auctionFee,auctionExtra,auctionWait=nil,nil,nil,nil end
    if materialState=='empty' then materials,disenchantFee,disenchantExtra,disenchantWait=nil,nil,nil,nil end
    local comparison=ns.RunDiagnostic('manual_trade',function()
        return ns.CompareManualDisposition(purchase,quantity,vendor,auction,auctionFee,auctionExtra,
            auctionWait,materials,disenchantFee,disenchantExtra,disenchantWait)
    end)
    if not comparison or comparison.allPricesUnknown then
        ns.SetStatusText(routeLines[1],'Kein Verkaufspreis bekannt. Ein Vergleich ist nicht möglich.','neutral')
        routeLines[2]:SetText(''); routeLines[3]:SetText('')
        return
    end
    for i,line in ipairs(routeLines) do
        local route=comparison.routes[i]
        if not route then line:SetText('')
        else
            local gain=route.expectedContributionCopper
            local tone=gain>0 and 'positive' or gain<0 and 'negative' or 'neutral'
            local wait=route.kind=='vendor' and 'keine AH-Wartezeit; Aufwand unbekannt'
                or route.waitDays~=nil and (route.waitDays..' Tage · manuelle Angabe') or 'unbekannt'
            ns.SetStatusText(line,route.label..' · Nettoerlös '..ns.FormatMoney(route.netProceedsCopper)
                ..' − Einkauf '..ns.FormatMoney(route.knownPurchaseCostCopper)
                ..' − Zusatzkosten '..ns.FormatMoney(route.additionalCostsCopper)
                ..' = erwarteter Beitrag '..ns.FormatMoney(gain)
                ..' · Gebühren '..ns.FormatMoney(route.feesCopper)
                ..' · Wartezeit '..wait..' · Risiko unbekannt',tone)
        end
    end
end)
ns.AddHelpTooltip(calculateComparison,'Verkaufswege vergleichen',
    'Gleich hohe erwartete Beiträge werden zugunsten des direkten NPC-Verkaufs sortiert. Wartezeit und Risiken werden nur aus ausdrücklich eingegebenen Angaben übernommen. Es wird keine Spielaktion ausgeführt.')
function ns.ShowDispositionComparison()
    if not ns.IsCombatLocked() then ns.RunDiagnostic('manual_trade',function() comparePanel:Show(); return true end) end
end
