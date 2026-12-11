local _, ns = ...

local ADDON_VERSION = '0.1.0-rc.29'
local MAX_EVENTS = 100
local ALLOWED_FEATURES = {
    main=true, money=true, bags=true, bank=true, auctions=true, professions=true,
    manual_trade=true, crafting=true, disenchant=true, watchlist=true, tradebook=true, settings=true,
}
local function integer(value, minimum, maximum)
    return type(value) == 'number' and value == value and value == math.floor(value)
        and value >= minimum and value <= maximum
end
local function safeText(value)
    return type(value) == 'string' and #value > 0 and #value <= 80
        and not value:find('[^%w%._%+ %-]') and value or nil
end
local function now()
    if type(GetServerTime) == 'function' then
        local ok, value = pcall(GetServerTime)
        if ok and integer(value, 1, 4102444800) then return value end
    end
    if type(time) == 'function' then
        local ok, value = pcall(time)
        if ok and integer(value, 1, 4102444800) then return value end
    end
    return nil
end
local function clientInfo()
    if type(GetBuildInfo) ~= 'function' then return {} end
    local ok, version, build, buildDate, interface = pcall(GetBuildInfo)
    if not ok then return {} end
    return {version=safeText(version), build=safeText(build), date=safeText(buildDate),
        interface=integer(interface, 1, 999999) and tostring(interface) or nil}
end

function ns.InitDiagnostics()
    local old = type(ForeverGoldTraderDiagnostics) == 'table' and ForeverGoldTraderDiagnostics or {}
    local client = clientInfo()
    local data = {schema=1, addon_version=ADDON_VERSION, client=client, features={}}
    data.compatibility = {target_interface=16001,
        interface_matches=(client.interface == '16001') and 'declared_match' or 'unknown',
        runtime_api_compatibility='unverified'}
    data.features = {
        main=type(CreateFrame) == 'function' and 'available' or 'api_missing',
        money=type(GetMoney) == 'function' and 'available' or 'api_missing',
        bags=type(GetContainerNumSlots) == 'function' and type(GetContainerItemID) == 'function' and 'available' or 'api_missing',
        bank=(type(GetBankSlotCost) == 'function' or type(NUM_BANKBAGSLOTS) == 'number') and 'available' or 'api_missing',
        auctions=type(GetNumAuctionItems) == 'function' and type(GetAuctionItemInfo) == 'function' and 'available' or 'api_missing',
        professions=type(GetTradeSkillLine) == 'function' and type(GetNumTradeSkills) == 'function' and 'available' or 'api_missing',
        manual_trade='available', crafting='available', disenchant='available',
        watchlist='available', tradebook='available', settings='available',
    }
    data.events, data.performance = {}, {}
    if type(old.events) == 'table' then
        local first = math.max(1, #old.events - MAX_EVENTS + 1)
        for index = first, #old.events do
            local row = old.events[index]
            if type(row) == 'table' and integer(row.time, 1, 4102444800)
                and ALLOWED_FEATURES[row.feature] and (row.status == 'ok' or row.status == 'error') then
                local code = row.status == 'error' and row.error_code or nil
                if row.status ~= 'error' or code == 'error' or code == 'api_unavailable' or code == 'time_unavailable' then
                    data.events[#data.events + 1] = {time=row.time, feature=row.feature,
                        status=row.status, error_code=code}
                end
            end
        end
    end
    if type(old.performance) == 'table' then
        for feature, row in pairs(old.performance) do
            if ALLOWED_FEATURES[feature] and type(row) == 'table'
                and integer(row.samples, 0, MAX_EVENTS)
                and type(row.last_ms) == 'number' and row.last_ms == row.last_ms and row.last_ms >= 0 and row.last_ms <= 60000
                and type(row.max_ms) == 'number' and row.max_ms == row.max_ms
                and row.max_ms >= row.last_ms and row.max_ms <= 60000 then
                data.performance[feature] = {samples=row.samples, last_ms=row.last_ms, max_ms=row.max_ms}
            end
        end
    end
    ForeverGoldTraderDiagnostics = data
    ns.diagnostics = data
end

function ns.RecordDiagnostic(feature, status, elapsedMilliseconds, errorCode)
    local data = ns.diagnostics
    if type(data) ~= 'table' or not ALLOWED_FEATURES[feature]
        or (status ~= 'ok' and status ~= 'error') then return false end
    local stamp = now()
    if not stamp then return false end
    if status == 'error' then
        if errorCode ~= 'api_unavailable' and errorCode ~= 'time_unavailable' then errorCode = 'error' end
    else
        errorCode = nil
    end
    data.events[#data.events + 1] = {time=stamp, feature=feature, status=status, error_code=errorCode}
    while #data.events > MAX_EVENTS do table.remove(data.events, 1) end
    if type(elapsedMilliseconds) == 'number' and elapsedMilliseconds == elapsedMilliseconds
        and elapsedMilliseconds >= 0 and elapsedMilliseconds <= 60000 then
        elapsedMilliseconds = math.floor(elapsedMilliseconds * 1000 + 0.5) / 1000
        local row = data.performance[feature]
        if type(row) ~= 'table' then row = {samples=0,last_ms=0,max_ms=0}; data.performance[feature] = row end
        row.samples = math.min(MAX_EVENTS, row.samples + 1)
        row.last_ms = elapsedMilliseconds
        row.max_ms = math.max(row.max_ms, elapsedMilliseconds)
    end
    return true
end

function ns.RunDiagnostic(feature, callback, ...)
    if type(callback) ~= 'function' or not ALLOWED_FEATURES[feature] then return false end
    local start
    if type(debugprofilestop) == 'function' then
        local ok, value = pcall(debugprofilestop)
        if ok and type(value) == 'number' then start = value end
    end
    local args = {...}
    local result = {pcall(function() return callback(unpack(args)) end)}
    local elapsed
    if start and type(debugprofilestop) == 'function' then
        local ok, finish = pcall(debugprofilestop)
        if ok and type(finish) == 'number' and finish >= start then elapsed = finish - start end
    end
    local returned = result[2]
    local unavailable = result[1] and (returned == false or returned == 'api_unavailable'
        or returned == 'time_unavailable')
    local status = result[1] and not unavailable and 'ok' or 'error'
    local code = not result[1] and 'error' or returned == 'time_unavailable' and 'time_unavailable'
        or unavailable and 'api_unavailable' or nil
    ns.RecordDiagnostic(feature, status, elapsed, code)
    if not result[1] then error(result[2], 0) end
    table.remove(result, 1)
    return unpack(result)
end

local events = CreateFrame('Frame')
ns.RegisterEvent(events,'ADDON_LOADED')
ns.RegisterEvent(events,'PLAYER_ENTERING_WORLD')
events:SetScript('OnEvent', function(_, event, name)
    if event == 'ADDON_LOADED' and name == 'ForeverGoldTrader' then
        ns.InitDiagnostics()
    elseif event == 'PLAYER_ENTERING_WORLD' and ns.diagnostics then
        ns.RecordDiagnostic('main', 'ok')
    end
end)
