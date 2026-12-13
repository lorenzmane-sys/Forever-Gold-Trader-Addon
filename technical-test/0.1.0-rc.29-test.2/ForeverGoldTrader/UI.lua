local _, ns = ...

local GOLD = {0.83, 0.67, 0.24}
local PANEL = {0.055, 0.047, 0.036, 0.96}
local BORDER = {0.36, 0.29, 0.15, 0.92}
local STATUS = {
    neutral={0.92, 0.90, 0.82},
    positive={0.42, 0.90, 0.48},
    warning={1.00, 0.78, 0.28},
    negative={1.00, 0.38, 0.34},
}
local panels = setmetatable({}, {__mode='k'})
local advancedWidgets = setmetatable({}, {__mode='k'})
local visiblePanels = setmetatable({}, {__mode='k'})
local fractions = {LEFT={0,0.5},RIGHT={1,0.5},TOP={0.5,1},BOTTOM={0.5,0},
    CENTER={0.5,0.5},TOPLEFT={0,1},TOPRIGHT={1,1},BOTTOMLEFT={0,0},BOTTOMRIGHT={1,0}}

local function panelCenter(panel, depth)
    if not panel or (depth or 0) > 3 then return nil end
    local point, relative, relativePoint, x, y = panel:GetPoint(1)
    local framePoint, parentPoint = fractions[point], fractions[relativePoint]
    if not framePoint or not parentPoint then return nil end
    local width, height = panel:GetWidth() * (panel._fgtScale or 1),
        panel:GetHeight() * (panel._fgtScale or 1)
    local parentX, parentY, parentWidth, parentHeight
    if relative == UIParent then
        parentX, parentY, parentWidth, parentHeight = 0, 0, UIParent:GetWidth(), UIParent:GetHeight()
    else
        parentX, parentY, parentWidth, parentHeight = panelCenter(relative, (depth or 0) + 1)
    end
    if parentX == nil then return nil end
    local anchorX = parentX + (parentPoint[1] - 0.5) * parentWidth + (x or 0)
    local anchorY = parentY + (parentPoint[2] - 0.5) * parentHeight + (y or 0)
    return anchorX - (framePoint[1] - 0.5) * width,
        anchorY - (framePoint[2] - 0.5) * height, width, height
end

local function updateVisibleRect(panel)
    local x, y, width, height = panelCenter(panel)
    if x ~= nil then visiblePanels[panel] = {x=x,y=y,width=width,height=height} end
end

local function fitPanelToUI(panel)
    local width = type(UIParent.GetWidth) == 'function' and UIParent:GetWidth() or panel._fgtWidth
    local height = type(UIParent.GetHeight) == 'function' and UIParent:GetHeight() or panel._fgtHeight
    if type(width) ~= 'number' or width <= 0 then width = panel._fgtWidth end
    if type(height) ~= 'number' or height <= 0 then height = panel._fgtHeight end
    local scale = math.min(1, math.max(0.5, (width - 32) / panel._fgtWidth),
        math.max(0.5, (height - 32) / panel._fgtHeight))
    ns.SetWidgetScale(panel, scale)
    panel._fgtScale = scale
end

local scaleEvents = CreateFrame('Frame')
ns.RegisterEvent(scaleEvents,'UI_SCALE_CHANGED')
ns.RegisterEvent(scaleEvents,'DISPLAY_SIZE_CHANGED')
scaleEvents:SetScript('OnEvent', function()
    for panel in pairs(panels) do
        fitPanelToUI(panel)
        if panel:IsShown() then updateVisibleRect(panel) end
    end
end)

local function validPoint(value)
    return value == 'CENTER' or value == 'TOP' or value == 'BOTTOM'
        or value == 'TOPLEFT' or value == 'TOPRIGHT'
        or value == 'BOTTOMLEFT' or value == 'BOTTOMRIGHT'
        or value == 'LEFT' or value == 'RIGHT'
end

local function validOffset(value)
    return type(value) == 'number' and value == value
        and value >= -10000 and value <= 10000 and value == math.floor(value)
end

function ns.SetStatusText(fontString, text, tone)
    if not fontString then return end
    fontString:SetText(text or '')
    local color = STATUS[tone] or STATUS.neutral
    fontString:SetTextColor(color[1], color[2], color[3])
end

function ns.CreatePanel(titleText, width, height, positionKey)
    local panel = CreateFrame('Frame', nil, UIParent, 'BackdropTemplate')
    panel._fgtTitle, panel._fgtPositionKey = titleText, positionKey
    panel:SetSize(width, height)
    panel._fgtWidth, panel._fgtHeight = width, height
    fitPanelToUI(panel)
    panels[panel] = true
    panel:SetPoint('CENTER')
    ns.ClampWidgetToScreen(panel)
    ns.SetWidgetMovable(panel, true)
    panel:SetFrameStrata('DIALOG')
    panel:EnableMouse(true)
    panel:Hide()

    local background = panel:CreateTexture(nil, 'BACKGROUND')
    background:SetAllPoints()
    ns.SetTextureColor(background, PANEL[1], PANEL[2], PANEL[3], PANEL[4])
    panel.background = background

    for _, edge in ipairs({'TOP', 'BOTTOM', 'LEFT', 'RIGHT'}) do
        local line = panel:CreateTexture(nil, 'BORDER')
        ns.SetTextureColor(line, BORDER[1], BORDER[2], BORDER[3], BORDER[4])
        if edge == 'TOP' or edge == 'BOTTOM' then
            line:SetHeight(2)
            line:SetPoint(edge, panel, edge, 0, 0)
            line:SetPoint('LEFT', panel, 'LEFT', 1, 0)
            line:SetPoint('RIGHT', panel, 'RIGHT', -1, 0)
        else
            line:SetWidth(2)
            line:SetPoint(edge, panel, edge, 0, 0)
            line:SetPoint('TOP', panel, 'TOP', 0, -1)
            line:SetPoint('BOTTOM', panel, 'BOTTOM', 0, 1)
        end
    end
    local header = CreateFrame('Frame', nil, panel)
    header:SetPoint('TOPLEFT', panel, 'TOPLEFT', 3, -3)
    header:SetPoint('TOPRIGHT', panel, 'TOPRIGHT', -34, -3)
    header:SetHeight(34)
    header:EnableMouse(true)
    header:RegisterForDrag('LeftButton')
    header:SetScript('OnDragStart', function()
        if panel._fgtDocked and ns.settings and ns.settings.dockWindows then return end
        ns.StartWidgetMoving(panel)
    end)
    header:SetScript('OnDragStop', function()
        ns.StopWidgetMoving(panel)
        if positionKey then ns.SavePanelPosition(positionKey, panel) end
        updateVisibleRect(panel)
        if positionKey == 'main' and ns.ArrangeOpenPanels then ns.ArrangeOpenPanels() end
    end)

    local title = panel:CreateFontString(nil, 'OVERLAY', 'GameFontNormalLarge')
    title:SetPoint('LEFT', header, 'LEFT', 12, 0)
    title:SetPoint('RIGHT', header, 'RIGHT', -4, 0)
    title:SetJustifyH('LEFT')
    title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    title:SetText(titleText)
    panel.title = title

    local close = CreateFrame('Button', nil, panel, 'UIPanelCloseButton')
    close:SetPoint('TOPRIGHT', panel, 'TOPRIGHT', -3, -3)
    close:SetScript('OnClick', function()
        if ns.IsCombatLocked() then return end
        if positionKey == 'main' then
            for other in pairs(panels) do if other ~= panel then other:Hide() end end
        end
        panel:Hide()
    end)
    panel.closeButton = close

    panel:SetScript('OnShow', function(self)
        local restored = positionKey and ns.RestorePanelPosition(positionKey, self)
        if not restored then
            local screenWidth = UIParent:GetWidth()
            local screenHeight = UIParent:GetHeight()
            local panelWidth, panelHeight = self:GetWidth() * (self._fgtScale or 1),
                self:GetHeight() * (self._fgtScale or 1)
            local xEdge = math.max(0, screenWidth / 2 - panelWidth / 2 - 12)
            local yEdge = math.max(0, screenHeight / 2 - panelHeight / 2 - 12)
            local candidates = {
                {x=-xEdge,y=yEdge}, {x=xEdge,y=yEdge},
                {x=-xEdge,y=-yEdge}, {x=xEdge,y=-yEdge},
                {x=0,y=0},
            }
            local function overlaps(candidate)
                for other, rect in pairs(visiblePanels) do
                    if other ~= self then
                        if math.abs(candidate.x - rect.x) * 2 < panelWidth + rect.width
                            and math.abs(candidate.y - rect.y) * 2 < panelHeight + rect.height then
                            return true
                        end
                    end
                end
                return false
            end
            local chosen
            for _, candidate in ipairs(candidates) do
                if not overlaps(candidate) then chosen=candidate; break end
            end
            chosen = chosen or candidates[1]
            self:ClearAllPoints()
            self:SetPoint('CENTER', UIParent, 'CENTER', chosen.x, chosen.y)
        end
        updateVisibleRect(self)
        if self._fgtOnShow then self._fgtOnShow(self) end
        if self._fgtPositionKey ~= 'main' and ns.settings and ns.settings.dockWindows
            and ns.ArrangeOpenPanels then ns.ArrangeOpenPanels() end
    end)
    panel:SetScript('OnHide', function(self) visiblePanels[self] = nil end)
    return panel
end

function ns.RegisterAdvancedWidget(widget)
    if not widget then return false end
    advancedWidgets[widget] = true
    if ns.settings and ns.settings.advancedView then widget:Show() else widget:Hide() end
    return true
end

function ns.ApplyViewMode()
    local enabled = ns.settings and ns.settings.advancedView == true
    for widget in pairs(advancedWidgets) do
        if enabled then widget:Show() else widget:Hide() end
    end
end

function ns.SetPanelOnShow(panel, callback)
    if not panel or (callback ~= nil and type(callback) ~= 'function') then return false end
    panel._fgtOnShow = callback
    return true
end

function ns.SavePanelPosition(key, panel)
    if type(key) ~= 'string' or not ns.settings or not panel then return false end
    local point, relative, relativePoint, x, y = panel:GetPoint(1)
    if not validPoint(point) or relative ~= UIParent or not validPoint(relativePoint)
        or type(x) ~= 'number' or type(y) ~= 'number' then return false end
    ns.settings.windows = type(ns.settings.windows) == 'table' and ns.settings.windows or {}
    ns.settings.windows[key] = {
        point=point, relativePoint=relativePoint,
        x=math.max(-10000, math.min(10000, math.floor(x))),
        y=math.max(-10000, math.min(10000, math.floor(y))),
    }
    return true
end

function ns.RestorePanelPosition(key, panel)
    local row = ns.settings and ns.settings.windows and ns.settings.windows[key]
    if type(row) ~= 'table' or not validPoint(row.point) or not validPoint(row.relativePoint)
        or not validOffset(row.x) or not validOffset(row.y) then return false end
    panel:ClearAllPoints()
    panel:SetPoint(row.point, UIParent, row.relativePoint, row.x, row.y)
    return true
end

local function mainPanel()
    for candidate in pairs(panels) do
        if candidate._fgtPositionKey == 'main' then return candidate end
    end
end

function ns.DockPanel(panel)
    local main = mainPanel()
    if not panel or not main or not main:IsShown() or panel == main then return false end
    local x, y = 0, 0
    local point, relative, relativePoint, offsetX, offsetY = main:GetPoint(1)
    if point == 'CENTER' and relative == UIParent and relativePoint == 'CENTER' then
        x, y = offsetX or 0, offsetY or 0
    end
    local screenWidth = UIParent:GetWidth()
    local mainWidth = main:GetWidth() * (main._fgtScale or 1)
    local childWidth = panel:GetWidth() * (panel._fgtScale or 1)
    local rightFits = x + mainWidth / 2 + childWidth + 18 <= screenWidth / 2
    panel:ClearAllPoints()
    if rightFits then
        panel:SetPoint('LEFT', main, 'RIGHT', 10, 0)
        panel._fgtDockSide = 'right'
    else
        panel:SetPoint('RIGHT', main, 'LEFT', -10, 0)
        panel._fgtDockSide = 'left'
    end
    panel._fgtDocked = true
    updateVisibleRect(panel)
    return true
end

local function undockPanel(panel)
    if not panel._fgtDocked then return end
    local main = mainPanel()
    if not main then return end
    local x, y = 0, 0
    local point, relative, relativePoint, offsetX, offsetY = main:GetPoint(1)
    if point == 'CENTER' and relative == UIParent and relativePoint == 'CENTER' then
        x, y = offsetX or 0, offsetY or 0
    end
    local mainWidth = main:GetWidth() * (main._fgtScale or 1)
    local childWidth = panel:GetWidth() * (panel._fgtScale or 1)
    local direction = panel._fgtDockSide == 'right' and 1 or -1
    x = x + direction * (mainWidth / 2 + childWidth / 2 + 10)
    panel:ClearAllPoints()
    panel:SetPoint('CENTER', UIParent, 'CENTER', x, y)
    panel._fgtDocked, panel._fgtDockSide = false, nil
    if panel._fgtPositionKey then ns.SavePanelPosition(panel._fgtPositionKey, panel) end
    updateVisibleRect(panel)
end

function ns.ArrangeOpenPanels()
    if not ns.settings or not ns.settings.dockWindows then
        for panel in pairs(panels) do undockPanel(panel) end
        return false
    end
    for panel in pairs(panels) do
        if panel ~= mainPanel() and panel:IsShown() then ns.DockPanel(panel) end
    end
    return true
end

function ns.CreateMoneyInputs(parent, x, y, width)
    width = width or 55
    local fields = {}
    for i, unit in ipairs({'G', 'S', 'K'}) do
        local edit = CreateFrame('EditBox', nil, parent, 'InputBoxTemplate')
        edit:SetSize(width, 24)
        edit:SetPoint('TOPLEFT', parent, 'TOPLEFT', x + (i - 1) * (width + 20), y)
        edit:SetAutoFocus(false)
        edit:SetNumeric(true)
        edit:SetJustifyH('CENTER')
        edit:SetMaxLetters(i == 1 and 5 or 2)
        local suffix = parent:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
        suffix:SetPoint('LEFT', edit, 'RIGHT', 3, 0)
        suffix:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        suffix:SetText(unit)
        fields[i] = edit
    end
    return fields
end

function ns.CreateSection(parent, label, x, y, width, height)
    local section = CreateFrame('Frame', nil, parent)
    section:SetPoint('TOPLEFT', parent, 'TOPLEFT', x, y)
    section:SetSize(width, height)
    local background = section:CreateTexture(nil, 'BACKGROUND')
    background:SetAllPoints()
    ns.SetTextureColor(background, 0.09, 0.075, 0.055, 0.92)
    local rule = section:CreateTexture(nil, 'BORDER')
    rule:SetPoint('TOPLEFT', section, 'TOPLEFT', 1, -1)
    rule:SetPoint('TOPRIGHT', section, 'TOPRIGHT', -1, -1)
    rule:SetHeight(1)
    ns.SetTextureColor(rule, GOLD[1] * 0.65, GOLD[2] * 0.65, GOLD[3] * 0.65, 0.8)
    local heading = section:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
    heading:SetPoint('TOPLEFT', section, 'TOPLEFT', 12, -9)
    heading:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    heading:SetText(label)
    section.heading = heading
    return section
end

function ns.ReadMoneyInputs(fields, allowEmpty)
    if type(fields) ~= 'table' or #fields ~= 3 then return nil, 'invalid' end
    local raw = {}
    local allEmpty = true
    for i, edit in ipairs(fields) do
        raw[i] = edit:GetText()
        if raw[i] ~= '' then allEmpty = false end
    end
    if allEmpty and allowEmpty then return nil, 'empty' end
    local g, s, c = raw[1] == '' and 0 or tonumber(raw[1]),
        raw[2] == '' and 0 or tonumber(raw[2]), raw[3] == '' and 0 or tonumber(raw[3])
    if not g or not s or not c or g < 0 or g > 99999 or s < 0 or s > 99
        or c < 0 or c > 99 or g ~= math.floor(g) or s ~= math.floor(s) or c ~= math.floor(c) then
        return nil, 'invalid'
    end
    return g * 10000 + s * 100 + c
end

function ns.WriteMoneyInputs(fields, copper)
    if type(fields) ~= 'table' or #fields ~= 3 or type(copper) ~= 'number'
        or copper < 0 or copper ~= math.floor(copper) then return false end
    fields[1]:SetText(tostring(math.floor(copper / 10000)))
    fields[2]:SetText(tostring(math.floor(copper / 100) % 100))
    fields[3]:SetText(tostring(copper % 100))
    return true
end

function ns.AddHelpTooltip(widget, title, body)
    if not widget or type(widget.EnableMouse)~='function'
        or (type(body)~='string' and type(body)~='function') then return false end
    widget:EnableMouse(true)
    local function onEnter(self)
        if ns.settings and ns.settings.helpTooltips == false then return end
        if not GameTooltip or type(GameTooltip.SetOwner)~='function'
            or type(GameTooltip.SetText)~='function' or type(GameTooltip.AddLine)~='function'
            or type(GameTooltip.Show)~='function' then return end
        local text = type(body)=='function' and body() or body
        if type(text)~='string' then return end
        GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
        GameTooltip:SetText(title, GOLD[1], GOLD[2], GOLD[3], true)
        GameTooltip:AddLine(text, 0.88, 0.88, 0.84, true)
        GameTooltip:Show()
    end
    local function onLeave()
        if GameTooltip and type(GameTooltip.Hide)=='function' then GameTooltip:Hide() end
    end
    local hookOK, hookScript = pcall(function() return widget.HookScript end)
    if hookOK and type(hookScript)=='function' then
        widget:HookScript('OnEnter', onEnter)
        widget:HookScript('OnLeave', onLeave)
    elseif type(widget.SetScript)=='function' then
        widget:SetScript('OnEnter', onEnter)
        widget:SetScript('OnLeave', onLeave)
    else
        return false
    end
    return true
end

function ns.CreateScrollArea(parent, left, top, right, bottom)
    local scroll = CreateFrame('ScrollFrame', nil, parent, 'UIPanelScrollFrameTemplate')
    scroll:SetPoint('TOPLEFT', parent, 'TOPLEFT', left, top)
    scroll:SetPoint('BOTTOMRIGHT', parent, 'BOTTOMRIGHT', right, bottom)
    scroll:EnableMouseWheel(true)
    local child = CreateFrame('Frame', nil, scroll)
    child:SetSize(1, 1)
    scroll:SetScrollChild(child)
    local function fit()
        local width = scroll:GetWidth()
        if type(width) == 'number' and width > 0 then child:SetWidth(math.max(1, width - 28)) end
        if type(scroll.UpdateScrollChildRect) == 'function' then scroll:UpdateScrollChildRect() end
    end
    scroll:SetScript('OnSizeChanged', fit)
    scroll:SetScript('OnMouseWheel', function(self, delta)
        local contentHeight = child:GetHeight()
        local viewportHeight = self:GetHeight()
        local current = self:GetVerticalScroll()
        local maximum = math.max(0, contentHeight - viewportHeight)
        self:SetVerticalScroll(math.max(0, math.min(maximum, current - delta * 36)))
    end)
    scroll.child = child
    scroll.FitContent = fit
    return scroll, child
end
