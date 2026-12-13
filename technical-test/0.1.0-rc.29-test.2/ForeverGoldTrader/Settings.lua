local addon, ns = ...
local function integer(n, min)
    return type(n)=='number' and n>=min and n<=999999999 and n==math.floor(n)
end
local function profile(v)
    if type(v)~='table' or not integer(v.limit,1) or not integer(v.quantity,1) or not integer(v.budget,0) or not integer(v.reserve,0) then return nil end
    local result={limit=v.limit,quantity=v.quantity,budget=v.budget,reserve=v.reserve}
    for key,bounds in pairs({
        salePrice={1,999999999}, otherCost={0,999999999},
        feePercent={0,100}, minimumReturnPercent={0,10000}, itemExposure={0,999999999},
    }) do
        local value=v[key]
        if value~=nil then
            if not integer(value,bounds[1]) or value>bounds[2] then return nil end
            result[key]=value
        end
    end
    return result
end
local tradeKinds={purchase=true,sale=true,fee=true,cost=true}
local function validTimestamp(value)
    return type(value)=='number' and value==value and value>=1
        and value<=4102444800 and value==math.floor(value)
end
local function tradebook(value)
    local rows={}
    if type(value)~='table' then return rows end
    for _,row in ipairs(value) do
        if #rows>=5000 then break end
        if type(row)=='table' and tradeKinds[row.kind]
            and integer(row.amountCopper,1) and row.amountCopper<=999999999
            and validTimestamp(row.timestamp) then
            local itemID,quantity=row.itemID,row.quantity
            local allocation
            if row.kind=='sale' and type(row.allocation)=='table' then
                local candidate={}
                local valid=true
                for _,field in ipairs({'costBasisCopper','feeCopper','otherCostCopper'}) do
                    local amount=row.allocation[field]
                    if amount~=nil then
                        if not integer(amount,0) or amount>999999999 then valid=false; break end
                        candidate[field]=amount
                    end
                end
                if valid then allocation=candidate end
            end
            local itemRequired=row.kind=='purchase' or row.kind=='sale'
            if itemRequired then
                if integer(itemID,1) and itemID<=999999999 and integer(quantity,1) and quantity<=999999 then
                    rows[#rows+1]={kind=row.kind,itemID=itemID,quantity=quantity,
                        amountCopper=row.amountCopper,timestamp=row.timestamp,source='manual-confirmed',
                        allocation=allocation}
                end
            elseif (itemID==nil or (integer(itemID,1) and itemID<=999999999))
                and (quantity==nil or (integer(quantity,1) and quantity<=999999)) then
                rows[#rows+1]={kind=row.kind,itemID=itemID,quantity=quantity,
                    amountCopper=row.amountCopper,timestamp=row.timestamp,source='manual-confirmed'}
            end
        end
    end
    return rows
end
local frame=CreateFrame('Frame')
ns.RegisterEvent(frame,'ADDON_LOADED')
frame:SetScript('OnEvent',function(self,_,name)
    if name~=addon then return end
    local old=type(FGTTechnicalTestDB)=='table' and FGTTechnicalTestDB or {}
    local windows={}
    local points={CENTER=true,TOP=true,BOTTOM=true,LEFT=true,RIGHT=true,
        TOPLEFT=true,TOPRIGHT=true,BOTTOMLEFT=true,BOTTOMRIGHT=true}
    if type(old.windows)=='table' then
        for key,row in pairs(old.windows) do
            if type(key)=='string' and #key<=40 and type(row)=='table'
                and points[row.point] and points[row.relativePoint]
                and integer(row.x,-10000) and row.x<=10000
                and integer(row.y,-10000) and row.y<=10000 then
                windows[key]={point=row.point,relativePoint=row.relativePoint,x=row.x,y=row.y}
            end
        end
    end
    local db={schema=11,advancedView=old.advancedView==true,
        helpTooltips=old.helpTooltips~=false,dockWindows=old.dockWindows==true,profiles={},
        characters=type(old.characters)=='table' and old.characters or {},windows=windows,
        tradebook=tradebook(old.tradebook)}
    if type(old.profiles)=='table' then
        for id,v in pairs(old.profiles) do
            if integer(id,1) then db.profiles[id]=profile(v) end
        end
    end
    local b=type(old.budget)=='table' and old.budget or {}
    db.budget={reserve=integer(b.reserve,0) and b.reserve or 150000, trading=integer(b.trading,0) and b.trading or 270000, crafting=integer(b.crafting,0) and b.crafting or 50000,
        committed=integer(b.committed,0) and b.committed or nil}
    db.budget.percent=integer(b.percent,0) and b.percent<=100 and b.percent or 10
    db.budget.cap=integer(b.cap,0) and b.cap or 500000
    FGTTechnicalTestDB=db
    ns.settings=db
    if ns.ApplyViewMode then ns.ApplyViewMode() end
    self:UnregisterEvent('ADDON_LOADED')
end)
function ns.SetAdvancedView(v)
    if not ns.settings or type(v)~='boolean' then return false end
    ns.settings.advancedView=v
    if ns.ApplyViewMode then ns.ApplyViewMode() end
    return true
end
function ns.SetHelpTooltips(v)
    if not ns.settings or type(v)~='boolean' then return false end
    ns.settings.helpTooltips=v
    if not v and GameTooltip and type(GameTooltip.Hide)=='function' then
        GameTooltip:Hide()
    end
    return true
end
function ns.SetWindowDocking(v)
    if not ns.settings or type(v)~='boolean' then return false end
    ns.settings.dockWindows=v
    if ns.ArrangeOpenPanels then ns.ArrangeOpenPanels() end
    return true
end
function ns.SaveProfile(id,v)
    local clean=profile(v)
    if not ns.settings or not integer(id,1) or not clean then return false end
    ns.settings.profiles[id]=clean
    return true
end
function ns.LoadProfile(id)
    if not ns.settings or not integer(id,1) then return nil end
    return profile(ns.settings.profiles[id])
end
function ns.SetBudget(reserve,trading,crafting,percent,cap,committed)
    if not ns.settings or not integer(reserve,0) or not integer(trading,0) or not integer(crafting,0) then return false end
    if percent==nil then percent=ns.settings.budget.percent end
    if cap==nil then cap=ns.settings.budget.cap end
    if not integer(percent,0) or percent>100 or not integer(cap,0) then return false end
    if committed~=nil and not integer(committed,0) then return false end
    ns.settings.budget={reserve=reserve,trading=trading,crafting=crafting,percent=percent,cap=cap,committed=committed}
    return true
end
