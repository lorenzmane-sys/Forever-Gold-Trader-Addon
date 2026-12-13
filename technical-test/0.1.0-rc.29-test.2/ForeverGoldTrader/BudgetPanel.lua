local _, ns = ...
local panel=ns.CreatePanel('Forever Gold Trader · Budget & Einstellungen',520,560,'budget')
local fields={}
for i,name in ipairs({'Goldreserve','Handelsbudget','Herstellungsbudget','Artikelobergrenze',
    'Kapitalbindung (leer = unbekannt)'}) do
    local label=panel:CreateFontString(nil,'OVERLAY','GameFontNormal')
    label:SetPoint('TOPLEFT',20,-50-(i-1)*35)
    label:SetWidth(260)
    label:SetJustifyH('LEFT')
    label:SetText(name)
    fields[i]=ns.CreateMoneyInputs(panel,295,-44-(i-1)*35,55)
end
local percentLabel=panel:CreateFontString(nil,'OVERLAY','GameFontNormal')
percentLabel:SetPoint('TOPLEFT',20,-230)
percentLabel:SetText('Kapitalanteil je Artikel (%)')
local percent=CreateFrame('EditBox',nil,panel,'InputBoxTemplate')
percent:SetSize(55,24)
percent:SetPoint('TOPLEFT',295,-224)
percent:SetAutoFocus(false)
percent:SetNumeric(true)
percent:SetMaxLetters(3)
local status=panel:CreateFontString(nil,'OVERLAY','GameFontHighlight')
status:SetPoint('BOTTOM',0,15)
local viewMode=CreateFrame('Button',nil,panel,'UIPanelButtonTemplate')
viewMode:SetSize(224,26)
viewMode:SetPoint('TOPLEFT',20,-380)
viewMode:SetScript('OnClick',function()
    ns.SetAdvancedView(not ns.settings.advancedView)
    viewMode:SetText(ns.settings.advancedView and 'Ansicht: Erweitert' or 'Ansicht: Einfach')
end)
local tooltipMode=CreateFrame('Button',nil,panel,'UIPanelButtonTemplate')
tooltipMode:SetSize(224,26)
tooltipMode:SetPoint('TOPLEFT',260,-380)
tooltipMode:SetScript('OnClick',function()
    ns.SetHelpTooltips(not ns.settings.helpTooltips)
    tooltipMode:SetText(ns.settings.helpTooltips and 'Hilfetooltips: An' or 'Hilfetooltips: Aus')
end)
local save=CreateFrame('Button',nil,panel,'UIPanelButtonTemplate')
save:SetSize(150,26)
save:SetPoint('BOTTOM',0,43)
save:SetText('Speichern')
save:SetScript('OnClick',function()
    local amounts={}
    for i,row in ipairs(fields) do
        amounts[i]=ns.ReadMoneyInputs(row,i==5)
        if i==5 and amounts[i]==nil then
            local _,state=ns.ReadMoneyInputs(row,true)
            if state=='empty' then amounts[i]=nil end
            if state=='invalid' then ns.SetStatusText(status,'Ungültige Kapitalbindung','warning'); return end
        end
        if i<5 and not amounts[i] then ns.SetStatusText(status,'Ungültiger Geldbetrag','warning'); return end
    end
    if ns.SetBudget(amounts[1],amounts[2],amounts[3],tonumber(percent:GetText()) or -1,amounts[4],amounts[5]) then
        ns.SetStatusText(status,amounts[5]~=nil and 'Lokal gespeichert · Kapitalbindung manuell erfasst'
            or 'Lokal gespeichert · Kapitalbindung bleibt unbekannt',amounts[5]~=nil and 'positive' or 'warning')
        if ns.RefreshMain then ns.RefreshMain() end
    else ns.SetStatusText(status,'Speichern fehlgeschlagen','warning') end
end)
function ns.ShowBudget()
    if ns.IsCombatLocked() or not ns.settings then return end
    local b=ns.settings.budget
    for i,n in ipairs({b.reserve,b.trading,b.crafting,b.cap}) do
        ns.WriteMoneyInputs(fields[i],n)
    end
    if b.committed~=nil then ns.WriteMoneyInputs(fields[5],b.committed)
    else for _,edit in ipairs(fields[5]) do edit:SetText('') end end
    percent:SetText(tostring(b.percent))
    viewMode:SetText(ns.settings.advancedView and 'Ansicht: Erweitert' or 'Ansicht: Einfach')
    tooltipMode:SetText(ns.settings.helpTooltips and 'Hilfetooltips: An' or 'Hilfetooltips: Aus')
    status:SetText('')
    panel:Show()
end
local events=CreateFrame('Frame')
ns.RegisterEvent(events,'PLAYER_REGEN_DISABLED')
ns.RegisterEvent(events,'PLAYER_ENTERING_WORLD')
events:SetScript('OnEvent',function() panel:Hide() end)
