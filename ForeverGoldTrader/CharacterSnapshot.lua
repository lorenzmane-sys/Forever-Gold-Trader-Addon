local _, ns = ...

local function integer(value, minimum)
    return type(value) == 'number' and value == math.floor(value) and value >= minimum
end

local function timestamp()
    local value
    if type(GetServerTime) == 'function' then
        local ok, result = pcall(GetServerTime)
        if ok then value = result end
    end
    if not integer(value, 1) and type(time) == 'function' then value = time() end
    return integer(value, 1) and value or nil
end

local function character()
    if type(UnitName) ~= 'function' or type(GetRealmName) ~= 'function' then return nil end
    local ok, name = pcall(UnitName, 'player')
    local realmOk, realm = pcall(GetRealmName)
    if not ok or not realmOk or type(name) ~= 'string' or name == '' or type(realm) ~= 'string' or realm == '' then
        return nil
    end
    return name .. '-' .. realm, name, realm
end

local function ensureCharacter()
    local key, name, realm = character()
    if not key or not ns.settings then return nil end
    local db = ns.settings.characters
    if type(db) ~= 'table' then db = {}; ns.settings.characters = db end
    local row = type(db[key]) == 'table' and db[key] or {}
    row.name, row.realm = name, realm
    db[key] = row
    return row
end

local function itemsIn(containers)
    if type(GetContainerNumSlots) ~= 'function' or type(GetContainerItemID) ~= 'function'
        or type(GetContainerItemInfo) ~= 'function' then return nil end
    local result = {}
    for _, container in ipairs(containers) do
        local ok, slots = pcall(GetContainerNumSlots, container)
        if not ok or not integer(slots, 0) then return nil end
        for slot = 1, slots do
            local idOk, itemID = pcall(GetContainerItemID, container, slot)
            local infoOk, _, quantity = pcall(GetContainerItemInfo, container, slot)
            if not idOk or not infoOk then return nil end
            if integer(itemID, 1) then
                if not integer(quantity, 1) then return nil end
                result[#result + 1] = {item_id=itemID, quantity=quantity, container=container, slot=slot}
            elseif itemID ~= nil then
                return nil
            end
        end
    end
    return result
end

local function bagContainers()
    if not integer(NUM_BAG_SLOTS, 0) then return nil end
    local result = {}
    for container = 0, NUM_BAG_SLOTS do result[#result + 1] = container end
    return result
end

local function bankContainers()
    if not integer(NUM_BAG_SLOTS, 0) or not integer(NUM_BANKBAGSLOTS, 0) then return nil end
    local result = {-1}
    for container = NUM_BAG_SLOTS + 1, NUM_BAG_SLOTS + NUM_BANKBAGSLOTS do result[#result + 1] = container end
    return result
end

local function captureMoney()
    local row, stamp = ensureCharacter(), timestamp()
    if not row or not stamp then return false, 'time_unavailable' end
    if type(GetMoney) ~= 'function' then return false, 'api_unavailable' end
    local ok, copper = pcall(GetMoney)
    if ok and integer(copper, 0) then
        row.money = {copper=copper, observed_at=stamp, source='GetMoney'}
        return true
    end
    return false, 'api_unavailable'
end

local function captureBags()
    local row, stamp = ensureCharacter(), timestamp()
    if not row or not stamp then return false, 'time_unavailable' end
    local containers = bagContainers()
    local items = containers and itemsIn(containers) or nil
    row.bags = items and {status='complete', observed_at=stamp, items=items}
        or {status='unavailable', observed_at=stamp}
    if items then return true end
    return false, 'api_unavailable'
end

local function captureBank()
    local row, stamp = ensureCharacter(), timestamp()
    if not row or not stamp then return false, 'time_unavailable' end
    local containers = bankContainers()
    local items = containers and itemsIn(containers) or nil
    row.bank = items and {status='complete', observed_at=stamp, items=items}
        or {status='unavailable', observed_at=stamp}
    if items then return true end
    return false, 'api_unavailable'
end

local function captureAuctions()
    local row, stamp = ensureCharacter(), timestamp()
    if not row or not stamp then return false, 'time_unavailable' end
    if type(GetNumAuctionItems) ~= 'function' or type(GetAuctionItemInfo) ~= 'function' then
        row.auctions = {status='unavailable', observed_at=stamp}
        return false, 'api_unavailable'
    end
    local ok, count = pcall(GetNumAuctionItems, 'owner')
    if not ok or not integer(count, 0) then
        row.auctions = {status='unavailable', observed_at=stamp}
        return false, 'api_unavailable'
    end
    local listings = {}
    for index = 1, count do
        local infoOk, name, _, quantity, _, _, _, _, _, buyout, _, _, _, _, _, _, _, itemID =
            pcall(GetAuctionItemInfo, 'owner', index)
        if not infoOk then
            row.auctions = {status='unavailable', observed_at=stamp}
            return false, 'api_unavailable'
        end
        if not integer(itemID, 1) and type(GetAuctionItemLink) == 'function' then
            local linkOk, link = pcall(GetAuctionItemLink, 'owner', index)
            if linkOk and type(link) == 'string' then itemID = tonumber(link:match('item:(%d+)')) end
        end
        if not integer(itemID, 1) or not integer(quantity, 1) or not integer(buyout, 0) then
            row.auctions = {status='unavailable', observed_at=stamp}
            return false, 'api_unavailable'
        end
        listings[#listings + 1] = {item_id=itemID, quantity=quantity, buyout_copper=buyout}
    end
    row.auctions = {status='complete', observed_at=stamp, listings=listings,
        cost_basis_status='unknown', deposit_status='unknown'}
    return true
end

local function captureProfession()
    local row = ensureCharacter()
    if not row then return false, 'time_unavailable' end
    if type(GetTradeSkillLine) ~= 'function' or type(GetNumTradeSkills) ~= 'function'
        or type(GetTradeSkillInfo) ~= 'function' or type(GetTradeSkillRecipeLink) ~= 'function'
        or type(GetTradeSkillNumMade) ~= 'function' then
        row.profession = {status='unavailable', observed_at=timestamp()}
        return false, 'api_unavailable'
    end
    local ok, name, rank, maxRank, count, _, skillLine = pcall(GetTradeSkillLine)
    local stamp = timestamp()
    if not ok or type(name) ~= 'string' or name == '' or not integer(rank, 0)
        or not integer(maxRank, 0) or not integer(count, 0) or not stamp then
        row.profession = {status='unavailable', observed_at=stamp}
        return false, stamp and 'api_unavailable' or 'time_unavailable'
    end
    local recipes = {}
    for index = 1, count do
        local infoOk, recipeName = pcall(GetTradeSkillInfo, index)
        local linkOk, link = pcall(GetTradeSkillRecipeLink, index)
        local madeOk, minMade, maxMade = pcall(GetTradeSkillNumMade, index)
        if not infoOk or not linkOk or not madeOk or type(recipeName) ~= 'string' then
            row.profession = {status='unavailable', observed_at=stamp}
            return false, 'api_unavailable'
        end
        local recipeID = type(link) == 'string' and tonumber(link:match('enchant:(%d+)') or link:match('trade:%d+:(%d+)')) or nil
        local itemID = type(link) == 'string' and tonumber(link:match('item:(%d+)')) or nil
        if integer(recipeID, 1) then
            recipes[#recipes + 1] = {recipe_id=recipeID, item_id=integer(itemID, 1) and itemID or nil,
                name=recipeName, output_min=integer(minMade, 1) and minMade or nil,
                output_max=integer(maxMade, 1) and maxMade or nil, learned=true}
        end
    end
    row.profession = {status='complete', observed_at=stamp, name=name,
        skill=rank, max_skill=maxRank, skill_line=integer(skillLine, 0) and skillLine or nil,
        recipes=recipes, skillup_chance_status='unknown'}
    return true
end

local frame = CreateFrame('Frame')
local bankOpen = false
for _, event in ipairs({'PLAYER_ENTERING_WORLD', 'PLAYER_MONEY', 'BAG_UPDATE',
    'BANKFRAME_OPENED', 'BANKFRAME_CLOSED', 'PLAYERBANKSLOTS_CHANGED',
    'AUCTION_OWNED_LIST_UPDATE', 'TRADE_SKILL_SHOW'}) do
    ns.RegisterEvent(frame,event)
end
frame:SetScript('OnEvent', function(_, event)
    if not ns.settings then return end
    local function run(feature, callback)
        if type(ns.RunDiagnostic) == 'function' then return ns.RunDiagnostic(feature, callback) end
        return callback()
    end
    if event == 'PLAYER_ENTERING_WORLD' then
        run('money', captureMoney)
        run('bags', captureBags)
    elseif event == 'PLAYER_MONEY' then
        run('money', captureMoney)
    elseif event == 'BAG_UPDATE' then
        run('bags', captureBags)
    elseif event == 'BANKFRAME_OPENED' then
        bankOpen = true
        run('bank', captureBank)
    elseif event == 'BANKFRAME_CLOSED' then
        bankOpen = false
    elseif event == 'PLAYERBANKSLOTS_CHANGED' and bankOpen then
        run('bank', captureBank)
    elseif event == 'AUCTION_OWNED_LIST_UPDATE' then
        run('auctions', captureAuctions)
    elseif event == 'TRADE_SKILL_SHOW' then
        run('professions', captureProfession)
    end
end)
