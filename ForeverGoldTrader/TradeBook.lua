local _, ns = ...

local panel = ns.CreatePanel('FGT · Handelsbuch', 720, 650, 'tradebook')
local form = ns.CreateSection(panel, 'Manuell erfassen · Eintrag wird lokal gespeichert', 16, -48, 688, 360)
local selectedKind = 'purchase'
local typeStatus = form:CreateFontString(nil, 'OVERLAY', 'GameFontDisableSmall')
typeStatus:SetPoint('BOTTOMLEFT', form, 'BOTTOMLEFT', 14, 12)
typeStatus:SetText('Buchungstyp: Kauf')
local typeButtons = {}
local showSaleAllocation
local kinds = {
    {'purchase','Kauf'}, {'sale','Verkauf'}, {'fee','Gebühr'}, {'cost','Weitere Kosten'},
}
local function chooseKind(kind, labelText)
    return function()
        selectedKind = kind
        ns.SetStatusText(typeStatus, 'Buchungstyp: ' .. labelText, 'neutral')
        showSaleAllocation(kind=='sale')
    end
end
for i, row in ipairs(kinds) do
    local kind, labelText = row[1], row[2]
    local button = CreateFrame('Button', nil, form, 'UIPanelButtonTemplate')
    button:SetSize(145, 26)
    button:SetPoint('TOPLEFT', form, 'TOPLEFT', 12 + (i - 1) * 157, -31)
    button:SetText(labelText)
    button:SetScript('OnClick', chooseKind(kind,labelText))
    typeButtons[i] = button
end
local function label(text, y)
    local fs = form:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
    fs:SetPoint('TOPLEFT', form, 'TOPLEFT', 14, y)
    fs:SetWidth(250)
    fs:SetJustifyH('LEFT')
    fs:SetText(text)
end
label('Artikel-ID (bei Käufen/Verkäufen erforderlich)', -73)
local itemID = CreateFrame('EditBox', nil, form, 'InputBoxTemplate')
itemID._fgtField='itemID'
itemID:SetSize(150, 25)
itemID:SetPoint('TOPLEFT', form, 'TOPLEFT', 300, -69)
itemID:SetNumeric(true)
itemID:SetAutoFocus(false)
itemID:SetMaxLetters(9)
itemID:SetJustifyH('CENTER')
label('Menge (bei Käufen/Verkäufen erforderlich)', -109)
local quantity = CreateFrame('EditBox', nil, form, 'InputBoxTemplate')
quantity._fgtField='quantity'
quantity:SetSize(150, 25)
quantity:SetPoint('TOPLEFT', form, 'TOPLEFT', 300, -105)
quantity:SetNumeric(true)
quantity:SetAutoFocus(false)
quantity:SetMaxLetters(6)
quantity:SetJustifyH('CENTER')
label('Kaufpreis / bestätigter Bruttoerlös / Betrag der Buchung', -145)
local amount = ns.CreateMoneyInputs(form, 300, -140, 55)
for i,edit in ipairs(amount) do edit._fgtField='amount'..i end
ns.AddHelpTooltip(amount[1], 'Betrag dieser Einzelbuchung',
    'Kaufpreis, bestätigter Bruttoverkauf, separat bestätigte Gebühr oder Kosten. Verkaufsspezifische Kosten für eine Gewinnrechnung unten direkt diesem Verkauf zuordnen.')
label('Diesem Verkauf zugeordnete Anschaffungskosten', -181)
local costBasis = ns.CreateMoneyInputs(form, 300, -176, 55)
for i,edit in ipairs(costBasis) do edit._fgtField='costBasis'..i end
label('Diesem Verkauf zugeordnete Gebühr', -217)
local saleFee = ns.CreateMoneyInputs(form, 300, -212, 55)
for i,edit in ipairs(saleFee) do edit._fgtField='saleFee'..i end
label('Diesem Verkauf zugeordnete weitere Kosten', -253)
local saleOtherCost = ns.CreateMoneyInputs(form, 300, -248, 55)
for i,edit in ipairs(saleOtherCost) do edit._fgtField='saleOther'..i end
local allocationHint = form:CreateFontString(nil, 'OVERLAY', 'GameFontDisableSmall')
allocationHint:SetPoint('BOTTOMLEFT', form, 'BOTTOMLEFT', 14, 8)
allocationHint:SetWidth(650)
allocationHint:SetJustifyH('LEFT')
allocationHint:SetWordWrap(true)
allocationHint:SetText('Leere Zuordnungsfelder bedeuten unbekannte Kosten, nicht null. Explizit 0 nur eingeben, wenn dieser Posten nachweislich nicht anfiel. Zugeordnete Beträge nicht zusätzlich als eigene Gebühr/Kostenbuchung erfassen.')
showSaleAllocation=function(visible)
    for _, widget in ipairs({costBasis[1],costBasis[2],costBasis[3],saleFee[1],saleFee[2],saleFee[3],
        saleOtherCost[1],saleOtherCost[2],saleOtherCost[3],allocationHint}) do
        if visible then widget:Show() else widget:Hide() end
    end
end
showSaleAllocation(false)

local add = CreateFrame('Button', nil, form, 'UIPanelButtonTemplate')
add:SetSize(180, 28)
add:SetPoint('BOTTOMRIGHT', form, 'BOTTOMRIGHT', -14, 12)
add:SetText('Eintrag bestätigen')
local notice = panel:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
notice:SetPoint('TOPLEFT', panel, 'TOPLEFT', 24, -417)
notice:SetWidth(675)
notice:SetJustifyH('LEFT')
notice:SetWordWrap(true)

local scroll, content = ns.CreateScrollArea(panel, 22, -450, -42, 48)
local displayRows = {}
local function clean(edit)
    edit:SetText('')
end
local function summaryText()
    local summary = ns.TradeBookSummary(ns.settings.tradebook)
    if not summary then return 'Kein lokales Handelsbuch.' end
    return 'Käufe ' .. summary.purchase.count .. ' · ' .. ns.FormatMoney(summary.purchase.copper)
        .. '    Verkäufe ' .. summary.sale.count .. ' · ' .. ns.FormatMoney(summary.sale.copper)
        .. '    Gebühren ' .. summary.fee.count .. ' · ' .. ns.FormatMoney(summary.fee.copper)
        .. '    Weitere Kosten ' .. summary.cost.count .. ' · ' .. ns.FormatMoney(summary.cost.copper)
        .. '    Vollständig realisierte Beiträge: ' .. summary.realized.completeCount
        .. ' · ' .. ns.FormatMoney(summary.realized.copper)
        .. ' · ' .. summary.realized.unknownCount .. ' Verkäufe mit fehlender/unvollständiger Kosten- oder Kaufzuordnung.'
end
local function refresh()
    if not ns.settings then return end
    local rows = ns.settings.tradebook or {}
    local summary=ns.TradeBookSummary(rows)
    local count = math.min(#rows, 30)
    content:SetHeight(math.max(1, count * 34))
    local names = {purchase='Kauf',sale='Verkauf',fee='Gebühr',cost='Kosten'}
    local colors = {purchase='|cffff776e',sale='|cff66e980',fee='|cffffd166',cost='|cffffd166'}
    for i = 1, count do
        local rowIndex=#rows-i+1
        local row = rows[rowIndex]
        local line = displayRows[i]
        if not line then
            line = content:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
            line:SetPoint('TOPLEFT', content, 'TOPLEFT', 8, -((i - 1) * 34))
            line:SetWidth(620)
            line:SetHeight(32)
            line:SetJustifyH('LEFT')
            line:SetWordWrap(true)
            displayRows[i] = line
        end
        local stamp = type(date) == 'function' and date('%d.%m.%Y %H:%M', row.timestamp) or tostring(row.timestamp)
        local item = row.itemID and (' · Artikel #' .. row.itemID) or ''
        local qty = row.quantity and (' · Menge ' .. row.quantity) or ''
        local contribution=''
        if row.kind=='sale' then
            local realized=summary.realized.byEntry[rowIndex]
            if realized and realized.known then
                contribution=' · realisierter, kostenallokierter Beitrag '
                    ..ns.FormatMoney(realized.copper)
            else contribution=' · Gewinn unbekannt: Kostenallokation oder Kaufbeleg unvollständig' end
        end
        line:SetText(stamp .. ' · ' .. colors[row.kind] .. names[row.kind] .. '|r'
            .. item .. qty .. ' · ' .. ns.FormatMoney(row.amountCopper) .. contribution
            .. ' · manuell, nicht unabhängig geprüft')
        line:Show()
    end
    for i = count + 1, #displayRows do displayRows[i]:Hide() end
    scroll:SetVerticalScroll(0)
    scroll:FitContent()
    ns.SetStatusText(notice, summaryText(), 'neutral')
end

add:SetScript('OnClick', function()
    if ns.IsCombatLocked() then return end
    local id = itemID:GetText() ~= '' and tonumber(itemID:GetText()) or nil
    local qty = quantity:GetText() ~= '' and tonumber(quantity:GetText()) or nil
    local copper = ns.ReadMoneyInputs(amount, false)
    if copper == nil then ns.SetStatusText(notice, 'Gesamtbetrag vollständig in Gold, Silber und Kupfer eingeben.', 'warning'); return end
    local allocation
    if selectedKind=='sale' then
        allocation={}
        for key, fields in pairs({costBasisCopper=costBasis,feeCopper=saleFee,otherCostCopper=saleOtherCost}) do
            local value,state=ns.ReadMoneyInputs(fields,true)
            if state=='invalid' then
                ns.SetStatusText(notice,'Zuordnung ungültig. Jeden Betrag vollständig in G/S/K eingeben oder alle drei Felder leer lassen.','warning')
                return
            end
            if state~='empty' then allocation[key]=value end
        end
    end
    local ok, err = ns.RecordTradeEvent(selectedKind, id, qty, copper, nil, allocation)
    if not ok then
        local messages = {['item-required']='Für Kauf/Verkauf Artikel-ID und Menge eingeben.',
            ['time-unavailable']='Lokale Uhrzeit nicht verfügbar; Eintrag wurde nicht gespeichert.',
            full='Handelsbuch voll (5000 Einträge); keine alten Daten wurden überschrieben.',
            ['allocation-invalid']='Kosten können nur einem Verkauf zugeordnet werden.'}
        ns.SetStatusText(notice, messages[err] or 'Eintrag ungültig; nicht gespeichert.', 'warning')
        return
    end
    clean(itemID); clean(quantity)
    for _, edit in ipairs(amount) do clean(edit) end
    for _, row in ipairs({costBasis,saleFee,saleOtherCost}) do for _,edit in ipairs(row) do clean(edit) end end
    ns.SetStatusText(notice, 'Manueller Eintrag gespeichert. Die Eingabe ist nicht unabhängig verifiziert und wird nicht als Gewinn gewertet.', 'warning')
    refresh()
end)
ns.AddHelpTooltip(add, 'Manuell bestätigen',
    'Speichert nur die eingegebenen Angaben in den lokalen SavedVariables. Keine automatische Erfassung, kein Upload und kein Gewinnabgleich.')
ns.SetPanelOnShow(panel, refresh)

function ns.ShowTradeBook()
    if ns.IsCombatLocked() then return end
    refresh()
    panel:Show()
end
