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

local function result(kind, gross, totalCost, feePercent, units)
    local sale = ns.CalculateNetSale(gross, feePercent, units)
    if not sale or not integer(totalCost, 0, MAX_SAFE_INTEGER) then return nil end
    local gain = sale.netCopper - totalCost
    if math.abs(gain) > MAX_SAFE_INTEGER then return nil end
    return {
        kind=kind, grossCopper=sale.grossCopper, feesCopper=sale.feeCopper,
        netProceedsCopper=sale.netCopper, totalCostCopper=totalCost,
        expectedContributionCopper=gain,
        returnPercent=totalCost > 0 and gain / totalCost * 100 or nil,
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
    return result('crafting', salePricePerOutput, totalCost, feePercent, units)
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
    return result('disenchant', expectedMaterialValuePerItem, totalCost, feePercent, itemCount)
end
