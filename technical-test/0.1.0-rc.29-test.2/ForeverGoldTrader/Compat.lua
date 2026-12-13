-- Defensive wrappers for client APIs that can vary between Forever builds.
-- Missing functions are treated as unavailable; no fallback performs actions.
local _, ns = ...

function ns.CallWidget(widget, method, ...)
    if not widget then return false end
    local lookupOK, callback = pcall(function() return widget[method] end)
    if not lookupOK or type(callback) ~= 'function' then return false end
    local ok, result = pcall(callback, widget, ...)
    return ok, result
end

function ns.RegisterEvent(frame, event)
    return ns.CallWidget(frame, 'RegisterEvent', event)
end

function ns.IsCombatLocked()
    if type(InCombatLockdown) ~= 'function' then return true end
    local ok, locked = pcall(InCombatLockdown)
    return not ok or locked == true
end

function ns.GetMoney()
    if type(GetMoney) ~= 'function' then return nil end
    local ok, value = pcall(GetMoney)
    if not ok or type(value) ~= 'number' or value < 0 or value ~= math.floor(value) then return nil end
    return value
end

function ns.GetItemInfo(itemID)
    if type(GetItemInfo) ~= 'function' then return nil, nil end
    local ok, name, _, _, _, _, _, _, _, _, texture = pcall(GetItemInfo, itemID)
    if not ok then return nil, nil end
    return type(name) == 'string' and name or nil, texture
end

function ns.SetTextureColor(texture, r, g, b, a)
    if not texture then return false end
    local lookupOK, setColor = pcall(function() return texture.SetColorTexture end)
    if lookupOK and type(setColor) == 'function' then
        return ns.CallWidget(texture, 'SetColorTexture', r, g, b, a)
    end
    local textureLookupOK, setTexture = pcall(function() return texture.SetTexture end)
    local colorLookupOK, setVertexColor = pcall(function() return texture.SetVertexColor end)
    if not textureLookupOK or type(setTexture) ~= 'function'
        or not colorLookupOK or type(setVertexColor) ~= 'function' then return false end
    local ok = ns.CallWidget(texture, 'SetTexture', 'Interface\\Buttons\\WHITE8X8')
    if not ok then return false end
    return ns.CallWidget(texture, 'SetVertexColor', r, g, b, a)
end

function ns.SetWidgetScale(widget, scale)
    return ns.CallWidget(widget, 'SetScale', scale)
end

function ns.SetWidgetMovable(widget, movable)
    return ns.CallWidget(widget, 'SetMovable', movable)
end

function ns.StartWidgetMoving(widget)
    if ns.IsCombatLocked() then return false end
    return ns.CallWidget(widget, 'StartMoving')
end

function ns.StopWidgetMoving(widget)
    return ns.CallWidget(widget, 'StopMovingOrSizing')
end

function ns.ClampWidgetToScreen(widget)
    return ns.CallWidget(widget, 'SetClampedToScreen', true)
end
