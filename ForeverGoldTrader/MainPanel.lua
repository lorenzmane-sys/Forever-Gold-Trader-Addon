local _, ns = ...

local panel = ns.CreatePanel('FGT · Handelsplatz', 520, 530, 'main')
local overview = ns.CreateSection(panel, 'Dein Kapital · aktuelle Figur', 16, -48, 488, 160)
local values = {}
local rows = {
    {'Goldbestand', 'cash'},
    {'Goldreserve', 'reserve'},
    {'Herstellungsbudget', 'crafting'},
    {'Kapitalbindung · manuelle Angabe', 'committed'},
    {'Nach Reserve liquide', 'liquid'},
    {'Verfügbares Handelsbudget', 'available'},
}
for i, row in ipairs(rows) do
    local y = -25 - (i - 1) * 22
    local label = overview:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
    label:SetPoint('TOPLEFT', overview, 'TOPLEFT', 14, y)
    label:SetWidth(280)
    label:SetJustifyH('LEFT')
    label:SetText(row[1])
    local value = overview:CreateFontString(nil, 'OVERLAY', 'GameFontHighlight')
    value:SetPoint('TOPRIGHT', overview, 'TOPRIGHT', -14, y)
    value:SetWidth(160)
    value:SetJustifyH('RIGHT')
    values[row[2]] = value
end

local status = panel:CreateFontString(nil, 'OVERLAY', 'GameFontHighlightSmall')
status:SetPoint('TOPLEFT', panel, 'TOPLEFT', 24, -208)
status:SetWidth(470)
status:SetJustifyH('LEFT')
status:SetWordWrap(true)

local function refresh()
    if not ns.settings then return end
    local budget = ns.settings.budget
    local cash = ns.GetMoney()
    local capital = ns.CapitalAvailability(cash,budget.reserve,budget.crafting,
        budget.trading,budget.committed)
    local available = capital and capital.available or nil
    values.cash:SetText(ns.FormatMoney(cash))
    values.reserve:SetText(ns.FormatMoney(budget.reserve))
    values.crafting:SetText(ns.FormatMoney(budget.crafting))
    values.committed:SetText(ns.FormatMoney(budget.committed))
    values.liquid:SetText(ns.FormatMoney(capital and capital.liquidAfterReserve or nil))
    values.available:SetText(ns.FormatMoney(available))
    if available == nil then
        ns.SetStatusText(status, 'Kapitalbindung oder Goldstand unbekannt. Budget-Einstellungen öffnen und bekannte Kapitalbindung eintragen; unbekannte Werte gelten nicht als 0.', 'warning')
    elseif capital.reserveShortfall>0 or capital.committedShortfall>0 then
        ns.SetStatusText(status, 'Reserve oder Kapitalbindung übersteigt die aktuell verfügbare Liquidität; neues Handelsbudget ist 0. Offene Auktionen/Kautionen werden nicht automatisch erfasst.', 'warning')
    else
        ns.SetStatusText(status, 'Gold gilt nur für diese Figur. Kapitalbindung und offene Auktionen/Kautionen werden nicht automatisch erfasst; Buchungen reservieren kein Kapital.', 'neutral')
    end
end
ns.RefreshMain = refresh

local function navButton(text, column, row, action, help)
    local button = CreateFrame('Button', nil, panel, 'UIPanelButtonTemplate')
    button:SetSize(224, 40)
    button:SetPoint('TOPLEFT', panel, 'TOPLEFT', 24 + column * 236, -252 - row * 50)
    button:SetText(text)
    button:SetScript('OnClick', function()
        if not ns.IsCombatLocked() then action() end
    end)
    ns.AddHelpTooltip(button, text, help)
    return button
end

navButton('Handelsrechner', 0, 0, function() ns.ShowQuickBuy() end,
    'Manuelle Szenariorechnung; keine Kauf- oder Verkaufsaktion.')
navButton('Herstellung', 1, 0, function() ns.ShowCraftingCalculator() end,
    'Manuelle Herstellungsrechnung mit ausdrücklich eingegebenen Kosten und Verkaufspreis.')
navButton('Entzauberung', 0, 1, function() ns.ShowDisenchantCalculator() end,
    'Manuelle Erwartungswert-Rechnung; Ausbeute und Verlustwahrscheinlichkeit werden nicht erfunden.')
navButton('Beobachtungsliste', 1, 1, function() ns.ShowWatchlist() end,
    'Lokal gespeicherte Artikelprofile und nur theoretische Budgetplanung.')
navButton('Handelsbuch', 0, 2, function() ns.ShowTradeBook() end,
    'Manuell bestätigte Einträge getrennt nach Kauf, Verkauf, Gebühr und Kosten. Kein automatischer Gewinnabgleich.')
navButton('Budget & Einstellungen', 1, 2, function() ns.ShowBudget() end,
    'Lokale Kapitalgrenzen und ausdrücklich gemeldete Gesamtbindung bearbeiten.')

local footer = panel:CreateFontString(nil, 'OVERLAY', 'GameFontDisableSmall')
footer:SetPoint('BOTTOM', panel, 'BOTTOM', 0, 12)
footer:SetText('Nur lokale Beratung · keine Spielaktionen')
-- The account-safety scope is already permanently visible as text; tooltips
-- are attached only to Frame widgets, never FontString regions.

ns.SetPanelOnShow(panel, refresh)
function ns.ShowMain()
    if ns.IsCombatLocked() then return end
    refresh()
    panel:Show()
end

local events = CreateFrame('Frame')
ns.RegisterEvent(events,'PLAYER_ENTERING_WORLD')
ns.RegisterEvent(events,'PLAYER_MONEY')
ns.RegisterEvent(events,'PLAYER_REGEN_DISABLED')
events:SetScript('OnEvent', function(_, event)
    if event == 'PLAYER_REGEN_DISABLED' then panel:Hide()
    elseif panel:IsShown() then refresh() end
end)
