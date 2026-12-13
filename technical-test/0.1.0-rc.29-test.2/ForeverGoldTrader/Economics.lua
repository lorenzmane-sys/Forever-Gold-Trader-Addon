local _, ns = ...

local MAX_COPPER = 999999999
local MAX_SAFE_INTEGER = 9007199254740991

local function integer(value, minimum, maximum)
    return type(value) == 'number' and value == value and value >= minimum
        and value <= maximum and value == math.floor(value)
end

local function safeProduct(a, b)
    local product = a * b
    return product <= MAX_SAFE_INTEGER and product or nil
end

local function result(kind, gross, totalCost, feePercent, units, costBreakdown)
    local sale = ns.CalculateNetSale(gross, feePercent, units)
    if not sale or not integer(totalCost, 0, MAX_SAFE_INTEGER) then return nil end
    local gain = sale.netCopper - totalCost
    if math.abs(gain) > MAX_SAFE_INTEGER then return nil end
    return {
        kind=kind, grossCopper=sale.grossCopper, feesCopper=sale.feeCopper,
        netProceedsCopper=sale.netCopper, totalCostCopper=totalCost,
        expectedContributionCopper=gain,
        returnPercent=totalCost > 0 and gain / totalCost * 100 or nil,
        costBreakdown=costBreakdown,
        units=units, forecastOnly=true, assumptions='manual',
        saleProbabilityKnown=false, timeKnown=false,
    }
end

-- Totals are entered explicitly; no recipe database, market feed or sale rate is inferred.
function ns.CalculateCraftingScenario(materialTotal, recipeCost, otherCost,
        salePricePerOutput, outputsPerCraft, craftCount, feePercent)
    if not integer(materialTotal, 0, MAX_COPPER)
        or not integer(recipeCost, 0, MAX_COPPER)
        or not integer(otherCost, 0, MAX_COPPER)
        or not integer(salePricePerOutput, 1, MAX_COPPER)
        or not integer(outputsPerCraft, 1, 999999)
        or not integer(craftCount, 1, 999999)
        or not integer(feePercent, 0, 100) then return nil end
    local units = safeProduct(outputsPerCraft, craftCount)
    local costA = materialTotal + recipeCost
    local totalCost = costA + otherCost
    if not units or totalCost > MAX_SAFE_INTEGER then return nil end
    return result('crafting', salePricePerOutput, totalCost, feePercent, units,
        {materials=materialTotal,recipe=recipeCost,other=otherCost})
end

-- Expected material value is a user-entered scenario total per item. Without
-- outcome distributions the calculator never derives a loss probability.
function ns.CalculateDisenchantScenario(purchasePerItem, itemCount,
        expectedMaterialValuePerItem, otherCostTotal, feePercent)
    if not integer(purchasePerItem, 1, MAX_COPPER)
        or not integer(itemCount, 1, 999999)
        or not integer(expectedMaterialValuePerItem, 0, MAX_COPPER)
        or not integer(otherCostTotal, 0, MAX_COPPER)
        or not integer(feePercent, 0, 100) then return nil end
    local purchaseTotal = safeProduct(purchasePerItem, itemCount)
    local gross = safeProduct(expectedMaterialValuePerItem, itemCount)
    if not purchaseTotal or not gross then return nil end
    local totalCost = purchaseTotal + otherCostTotal
    if totalCost > MAX_SAFE_INTEGER then return nil end
    return result('disenchant', expectedMaterialValuePerItem, totalCost, feePercent, itemCount,
        {purchase=purchaseTotal,other=otherCostTotal})
end

-- Manual-only comparison of three disposition routes. Nil prices mean unknown,
-- never zero. A deterministic tie favors an NPC sale as the immediate route;
-- all risk and sale-time estimates remain explicitly unknown unless entered.
function ns.CompareManualDisposition(purchasePerItem, itemCount, vendorPrice,
        auctionPrice, auctionFeePercent, auctionOtherCost, auctionWaitDays,
        materialValue, disenchantFeePercent, disenchantOtherCost, disenchantWaitDays)
    if not integer(purchasePerItem, 1, MAX_COPPER)
        or not integer(itemCount, 1, 999999) then return nil end
    local purchaseTotal = safeProduct(purchasePerItem, itemCount)
    if not purchaseTotal then return nil end
    local routes = {}
    local function add(kind, label, price, feePercent, otherCost, waitDays)
        if price == nil then return true end
        if not integer(price, 1, MAX_COPPER) or not integer(feePercent, 0, 100)
            or not integer(otherCost, 0, MAX_SAFE_INTEGER)
            or (waitDays ~= nil and not integer(waitDays, 0, 3650)) then return false end
        local sale = ns.CalculateNetSale(price, feePercent, itemCount)
        if not sale or sale.netCopper < otherCost then return false end
        local routeCost = purchaseTotal + otherCost
        if routeCost > MAX_SAFE_INTEGER then return false end
        routes[#routes + 1] = {kind=kind,label=label,
            grossProceedsCopper=sale.grossCopper, feesCopper=sale.feeCopper,
            additionalCostsCopper=otherCost, knownPurchaseCostCopper=purchaseTotal,
            netProceedsCopper=sale.netCopper - otherCost,
            expectedContributionCopper=sale.netCopper - routeCost,
            waitDays=waitDays, risk='unknown', forecastOnly=true,
            costFormula=ns.FormatMoney(sale.netCopper)..' − '
                ..ns.FormatMoney(purchaseTotal)..' − '..ns.FormatMoney(otherCost)}
        return true
    end
    if vendorPrice ~= nil and not add('vendor','NPC-Händler',vendorPrice,0,0,nil) then return nil end
    if auctionPrice ~= nil and not add('auction','Auktionshaus',auctionPrice,
        auctionFeePercent,auctionOtherCost,auctionWaitDays) then return nil end
    if materialValue ~= nil and not add('disenchant','Entzauberung',materialValue,
        disenchantFeePercent,disenchantOtherCost,disenchantWaitDays) then return nil end
    if #routes == 0 then return {routes={},best=nil,allPricesUnknown=true} end
    local priority = {vendor=1, auction=2, disenchant=3}
    table.sort(routes,function(a,b)
        if a.expectedContributionCopper == b.expectedContributionCopper then
            return priority[a.kind] < priority[b.kind]
        end
        return a.expectedContributionCopper > b.expectedContributionCopper
    end)
    return {routes=routes,best=routes[1],allPricesUnknown=false,
        purchaseTotalCopper=purchaseTotal,quantity=itemCount,forecastOnly=true}
end
