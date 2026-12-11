local _,ns=...
local panel=ns.CreatePanel('FGT · Beobachtungsliste',920,640,'watchlist')
local rows,page={},1
local sortMode=1
local pending=nil
local search=CreateFrame('EditBox',nil,panel,'InputBoxTemplate')
search:SetSize(240,24)
search:SetPoint('TOPLEFT',20,-45)
search:SetAutoFocus(false)
search:SetMaxLetters(80)
local sort=CreateFrame('Button',nil,panel,'UIPanelButtonTemplate')
sort:SetSize(170,24)
sort:SetPoint('TOPRIGHT',-20,-45)
sort:SetText('Sortierung: Name')
local function fold(s)
    return (s:gsub('Ä','ä'):gsub('Ö','ö'):gsub('Ü','ü'):lower())
end
local status=panel:CreateFontString(nil,'OVERLAY','GameFontHighlight')
status:SetPoint('BOTTOM',0,48)
for i=1,8 do
    local row=CreateFrame('Button',nil,panel,'UIPanelButtonTemplate')
    row:SetSize(670,29)
    row:SetPoint('TOPLEFT',20,-85-(i-1)*54)
    rows[i]=row
    row.market=row:CreateFontString(nil,'OVERLAY','GameFontHighlightSmall')
    row.market:SetPoint('TOPLEFT',row,'BOTTOMLEFT',8,-3)
    row.market:SetWidth(660)
    local remove=CreateFrame('Button',nil,panel,'UIPanelButtonTemplate')
    remove:SetSize(85,29)
    remove:SetPoint('LEFT',row,'RIGHT',5,0)
    remove:SetText('Entfernen')
    row.remove=remove
    row:SetScript('OnClick',function(self)
        if self.itemID and not ns.IsCombatLocked() then
            panel:Hide()
            ns.ShowQuickBuy(self.itemID)
        end
    end)
end
local function refresh()
    local preview=ns.WatchBudgetPreview(ns.GetMoney(),ns.settings.budget,ns.settings.profiles)
    local ids={}
    local names={}
    local query=fold(search:GetText())
    for id in pairs(ns.settings.profiles) do
        names[id]=fold(ns.GetItemInfo(id) or ('Artikel '..id))
        if names[id]:find(query,1,true) or tostring(id):find(query,1,true) then ids[#ids+1]=id end
    end
    table.sort(ids,function(a,b)
        local x,y
        if sortMode==1 then x,y=names[a],names[b]
        elseif sortMode==2 then x,y=ns.settings.profiles[a].limit,ns.settings.profiles[b].limit
        else x,y=a,b end
        if x==y then return a<b end
        return x<y
    end)
    local pages=math.max(1,math.ceil(#ids/8))
    page=math.max(1,math.min(page,pages))
    for i,row in ipairs(rows) do
        local id=ids[(page-1)*8+i]
        row.itemID=id
        if id then
            local p=ns.LoadProfile(id)
            local name=ns.GetItemInfo(id) or ('Artikel '..id)
            local allocation=preview and preview.byID[id]
            row:SetText(name..' | '..ns.FormatMoney(p.limit)..' / Stk. | Plan: '..(allocation and allocation.quantity or '?')..' / '..p.quantity)
            row.market:SetText('Preisquelle nicht freigegeben · keine Marktdaten verwendet')
            row:Show()
            row.remove:SetText(pending==id and 'Bestätigen' or 'Entfernen')
            row.remove:Show()
        else row:Hide(); row.remove:Hide() end
    end
    status:SetText('Seite '..page..' / '..pages..' – theoretischer Plan nach ID, keine Kaufempfehlung\n' .. (preview and ('Verplant: '..ns.FormatMoney(preview.total)..' | Rest: '..ns.FormatMoney(preview.remaining)) or 'Kapitalbindung unbekannt · kein Budgetplan') .. '\nGebundene Positionen werden nicht als null angesetzt')
end
for _,row in ipairs(rows) do
    local target=row
    target.remove:SetScript('OnClick',function()
        local id=target.itemID
        if not id or ns.IsCombatLocked() then return end
        if pending==id then ns.settings.profiles[id]=nil; pending=nil
        else pending=id end
        refresh()
    end)
end
search:SetScript('OnTextChanged',function()
    if not ns.settings then return end
    pending=nil; page=1; refresh()
end)
sort:SetScript('OnClick',function()
    sortMode=sortMode%3+1
    sort:SetText('Sortierung: '..({'Name','Preislimit','ID'})[sortMode])
    pending=nil; page=1; refresh()
end)
panel:SetScript('OnHide',function() pending=nil end)
for i,label in ipairs({'Zurück','Weiter'}) do
    local b=CreateFrame('Button',nil,panel,'UIPanelButtonTemplate')
    b:SetSize(100,26)
    b:SetPoint('BOTTOM',i==1 and -65 or 65,12)
    local step=i==1 and -1 or 1
    b:SetText(label)
    b:SetScript('OnClick',function() pending=nil; page=page+step; refresh() end)
end
function ns.ShowWatchlist()
    if ns.IsCombatLocked() or not ns.settings then return end
    page=1
    refresh()
    panel:Show()
end
local events=CreateFrame('Frame')
ns.RegisterEvent(events,'PLAYER_REGEN_DISABLED')
ns.RegisterEvent(events,'PLAYER_ENTERING_WORLD')
events:SetScript('OnEvent',function() panel:Hide() end)
