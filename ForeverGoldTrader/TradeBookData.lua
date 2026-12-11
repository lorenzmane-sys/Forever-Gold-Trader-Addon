local _, ns = ...

local MAX_COPPER = 999999999
local MAX_ROWS = 5000
local KINDS = {purchase=true,sale=true,fee=true,cost=true}

local function integer(value, minimum, maximum)
    return type(value) == 'number' and value == value and value >= minimum
        and value <= maximum and value == math.floor(value)
end

local ALLOCATION_FIELDS = {'costBasisCopper','feeCopper','otherCostCopper'}

local function cleanAllocation(kind, allocation)
    if allocation == nil then return nil end
    if kind ~= 'sale' or type(allocation) ~= 'table' then return false end
    local result = {}
    for _, field in ipairs(ALLOCATION_FIELDS) do
        local value = allocation[field]
        if value ~= nil then
            if not integer(value, 0, MAX_COPPER) then return false end
            result[field] = value
        end
    end
    return result
end

function ns.RecordTradeEvent(kind, itemID, quantity, amountCopper, timestamp, allocation)
    if not ns.settings or not KINDS[kind]
        or not integer(amountCopper, 1, MAX_COPPER) then return false, 'invalid' end
    if kind == 'purchase' or kind == 'sale' then
        if not integer(itemID, 1, 999999999) or not integer(quantity, 1, 999999) then
            return false, 'item-required'
        end
    elseif itemID ~= nil and not integer(itemID, 1, 999999999) then
        return false, 'item-invalid'
    elseif quantity ~= nil and not integer(quantity, 1, 999999) then
        return false, 'quantity-invalid'
    end
    local allocated = cleanAllocation(kind, allocation)
    if allocated == false then return false, 'allocation-invalid' end
    if timestamp == nil and type(time) == 'function' then timestamp = time() end
    if not integer(timestamp, 1, 4102444800) then return false, 'time-unavailable' end
    local rows = ns.settings.tradebook
    if type(rows) ~= 'table' then rows = {}; ns.settings.tradebook = rows end
    if #rows >= MAX_ROWS then return false, 'full' end
    rows[#rows + 1] = {kind=kind,itemID=itemID,quantity=quantity,
        amountCopper=amountCopper,timestamp=timestamp,source='manual-confirmed',
        allocation=allocated}
    return true
end

function ns.TradeBookSummary(rows)
    if type(rows) ~= 'table' then return nil end
    local summary = {purchase={count=0,copper=0},sale={count=0,copper=0},
        fee={count=0,copper=0},cost={count=0,copper=0},invalid=0,
        realized={completeCount=0,copper=0,unknownCount=0,byEntry={}}}
    local purchases, sales, saleRows = {}, {}, {}
    for rowIndex, row in ipairs(rows) do
        if type(row) == 'table' and KINDS[row.kind]
            and integer(row.amountCopper, 1, MAX_COPPER) then
            local bucket = summary[row.kind]
            bucket.count = bucket.count + 1
            bucket.copper = bucket.copper + row.amountCopper
            if row.kind=='purchase' and integer(row.itemID,1,999999999)
                and integer(row.quantity,1,999999) then
                local lot=purchases[row.itemID] or {quantity=0,copper=0}
                lot.quantity=lot.quantity+row.quantity
                lot.copper=lot.copper+row.amountCopper
                purchases[row.itemID]=lot
            elseif row.kind=='sale' and integer(row.itemID,1,999999999)
                and integer(row.quantity,1,999999) then
                local salesForItem=sales[row.itemID] or {quantity=0,allocatedCopper=0}
                salesForItem.quantity=salesForItem.quantity+row.quantity
                local allocation=type(row.allocation)=='table' and row.allocation or nil
                if allocation and integer(allocation.costBasisCopper,0,MAX_COPPER) then
                    salesForItem.allocatedCopper=salesForItem.allocatedCopper+allocation.costBasisCopper
                end
                sales[row.itemID]=salesForItem
                saleRows[#saleRows+1]={index=rowIndex,row=row}
            end
        else
            summary.invalid = summary.invalid + 1
        end
    end
    for _,entry in ipairs(saleRows) do
        local row=entry.row
        local allocation=type(row.allocation)=='table' and row.allocation or nil
        local itemSales=sales[row.itemID]
        local itemPurchases=purchases[row.itemID]
        local fullyAllocated=allocation and integer(allocation.costBasisCopper,0,MAX_COPPER)
            and integer(allocation.feeCopper,0,MAX_COPPER)
            and integer(allocation.otherCostCopper,0,MAX_COPPER)
        local backedByPurchases=itemPurchases and itemSales
            and itemSales.quantity<=itemPurchases.quantity
            and itemSales.allocatedCopper<=itemPurchases.copper
        if fullyAllocated and backedByPurchases then
            local contribution=row.amountCopper-allocation.costBasisCopper
                -allocation.feeCopper-allocation.otherCostCopper
            summary.realized.completeCount=summary.realized.completeCount+1
            summary.realized.copper=summary.realized.copper+contribution
            summary.realized.byEntry[entry.index]={known=true,copper=contribution}
        else
            summary.realized.unknownCount=summary.realized.unknownCount+1
            summary.realized.byEntry[entry.index]={known=false}
        end
    end
    return summary
end
