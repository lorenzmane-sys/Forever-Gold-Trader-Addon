local _, ns = ...

local MAX_COPPER = 999999999
local MAX_SAFE_INTEGER = 9007199254740991

local function integer(value, minimum, maximum)
    return type(value) == 'number' and value == value and value >= minimum
        and value <= maximum and value == math.floor(value)
end

-- Shared, explicit-fee arithmetic for manual forecasts and calculators.
function ns.CalculateNetSale(grossCopper, feePercent, units)
    units = units or 1
    if not integer(grossCopper, 1, MAX_COPPER)
        or not integer(feePercent, 0, 100)
        or not integer(units, 1, MAX_COPPER) then return nil end
    local feeEach = math.ceil(grossCopper * feePercent / 100)
    local feeTotal = feeEach * units
    local grossTotal = grossCopper * units
    if feeTotal > MAX_SAFE_INTEGER or grossTotal > MAX_SAFE_INTEGER then return nil end
    return {grossCopper=grossTotal,feeCopper=feeTotal,netCopper=grossTotal-feeTotal,
        feePerUnit=feeEach,units=units}
end

-- A manual, advisory-only scenario. Costs, fees, and the sale price must come
-- from the user; no market feed or sale probability is inferred here.
function ns.CalculateManualTrade(salePrice, feePercent, otherCost, purchaseLimit,
        quantity, budget, minimumReturnPercent)
    if not integer(salePrice, 1, MAX_COPPER)
        or not integer(feePercent, 0, 100)
        or not integer(otherCost, 0, MAX_COPPER)
        or not integer(purchaseLimit, 1, MAX_COPPER)
        or not integer(quantity, 1, MAX_COPPER)
        or not integer(budget, 0, MAX_COPPER)
        or (minimumReturnPercent ~= nil and not integer(minimumReturnPercent, 0, 10000)) then
        return nil
    end

    local sale = ns.CalculateNetSale(salePrice, feePercent)
    if not sale then return nil end
    local fee = sale.feeCopper
    local netSale = sale.netCopper
    local unitCost = purchaseLimit + otherCost
    if unitCost <= 0 or unitCost > MAX_SAFE_INTEGER then return nil end

    local affordable = math.floor(budget / unitCost)
    local plannedQuantity = math.min(quantity, affordable)
    local unitContribution = netSale - unitCost
    local totalContribution = unitContribution * plannedQuantity
    local knownCapital = unitCost * plannedQuantity
    if math.abs(totalContribution) > MAX_SAFE_INTEGER or knownCapital > MAX_SAFE_INTEGER then
        return nil
    end

    local maximumPurchasePrice
    if minimumReturnPercent ~= nil then
        local returnBasis = 100 + minimumReturnPercent
        local remaining = netSale * 100 - otherCost * returnBasis
        if remaining >= 0 then
            maximumPurchasePrice = math.floor(remaining / returnBasis)
        else
            maximumPurchasePrice = 0
        end
    end

    local returnPercent
    if knownCapital > 0 then returnPercent = (totalContribution / knownCapital) * 100 end
    return {
        salePrice=salePrice,
        feePercent=feePercent,
        feePerUnit=fee,
        netSalePerUnit=netSale,
        otherCostPerUnit=otherCost,
        purchaseLimit=purchaseLimit,
        unitContribution=unitContribution,
        requestedQuantity=quantity,
        plannedQuantity=plannedQuantity,
        knownCapital=knownCapital,
        totalContribution=totalContribution,
        returnPercent=returnPercent,
        minimumReturnPercent=minimumReturnPercent,
        maximumPurchasePrice=maximumPurchasePrice,
        depositIncluded=false,
        saleProbabilityKnown=false,
        advisoryOnly=true,
    }
end
