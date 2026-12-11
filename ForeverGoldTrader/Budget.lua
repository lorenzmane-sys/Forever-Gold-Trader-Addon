local _, ns = ...
local MAX_COPPER=999999999
local function valid(n)
    return type(n)=='number' and n>=0 and n<=MAX_COPPER and n==math.floor(n)
end
local function validCombined(n)
    return type(n)=='number' and n>=0 and n<=MAX_COPPER*2 and n==math.floor(n)
end
function ns.ItemCapitalLimit(cash,percent,cap,exposure)
    if not valid(cash) or not valid(percent) or percent>100 or not valid(cap) or not valid(exposure) then return nil end
    return math.max(0,math.min(math.floor(cash*percent/100),cap)-exposure)
end
function ns.CapitalAvailability(cash,reserve,crafting,trading,committed)
    if not valid(cash) or not validCombined(reserve) or not valid(crafting)
        or not valid(trading) or not valid(committed) then return nil end
    local protected=reserve+crafting
    local liquidAfterReserve=math.max(0,cash-protected)
    local beforeCommitted=math.min(liquidAfterReserve,trading)
    return {cash=cash,reserve=reserve,crafting=crafting,protected=protected,
        liquidAfterReserve=liquidAfterReserve,tradingLimit=trading,
        spendableBeforeCommitted=beforeCommitted,committed=committed,
        available=math.max(0,beforeCommitted-committed),
        reserveShortfall=math.max(0,protected-cash),
        committedShortfall=math.max(0,committed-beforeCommitted)}
end
function ns.SharedBudget(cash,reserve,trading,committed)
    local result=ns.CapitalAvailability(cash,reserve,0,trading,committed)
    return result and result.available or nil
end
function ns.AllocatePreview(cash,reserve,trading,committed,profiles)
    local available=ns.SharedBudget(cash,reserve,trading,committed)
    if available==nil or type(profiles)~='table' then return nil end
    local result,seen={},{}
    for i,p in ipairs(profiles) do
        if type(p)~='table' or not valid(p.id) or p.id==0 or seen[p.id] or not valid(p.limit) or p.limit==0 or not valid(p.quantity) or not valid(p.budget) then return nil end
        seen[p.id]=true
        local units=math.min(p.quantity,math.floor(math.min(available,p.budget)/p.limit))
        local cost=units*p.limit
        result[i]={id=p.id,quantity=units,reserved=cost}
        available=available-cost
    end
    return result,available
end
function ns.WatchBudgetPreview(cash,budget,profiles)
    if type(budget)~='table' or type(profiles)~='table' or not valid(budget.reserve)
        or not valid(budget.crafting) or not valid(budget.trading) or not valid(budget.committed) then return nil end
    local reserve=budget.reserve
    local ordered={}
    for id,p in pairs(profiles) do
        if not valid(id) or id==0 or type(p)~='table' or not valid(p.reserve)
            or not valid(p.budget) or not valid(p.itemExposure) then return nil end
        reserve=math.max(reserve,p.reserve)
        local itemCapForID=ns.ItemCapitalLimit(cash,budget.percent==nil and 10 or budget.percent,
            budget.cap==nil and 500000 or budget.cap,p.itemExposure)
        if itemCapForID==nil then return nil end
        ordered[#ordered+1]={id=id,limit=p.limit,quantity=p.quantity,
            budget=math.min(p.budget,itemCapForID)}
    end
    table.sort(ordered,function(a,b) return a.id<b.id end)
    local capital=ns.CapitalAvailability(cash,reserve,budget.crafting,budget.trading,budget.committed)
    if not capital then return nil end
    local result,left=ns.AllocatePreview(cash,reserve+budget.crafting,budget.trading,budget.committed,ordered)
    if not result then return nil end
    local byID,total={},0
    for _,row in ipairs(result) do byID[row.id]=row; total=total+row.reserved end
    return {byID=byID,total=total,remaining=left,capital=capital,hypothetical=true,
        committedKnown=true,manualExposureOnly=true}
end
