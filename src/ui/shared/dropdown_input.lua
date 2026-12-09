local stripInlineSprites = require("src/core/safe_values").StripInlineSprites

local DropdownInput = {}

local ESCAPE_SUBSCRIPTION = "notes_dropdown_escape"
local activeCombo

local function release(combo)
    if activeCombo ~= combo then return end
    activeCombo = nil
    if Event.KeyDown then Event.KeyDown.Unsubscribe(ESCAPE_SUBSCRIPTION) end
end

local function onKeyDown(event)
    if activeCombo and not event.isRepeat and event.gameKey == GameKey.ESCAPE then activeCombo:_Close() end
end

local function consumeInputWrite(combo, content)
    local pending = combo._pendingInputContents
    for index, value in ipairs(pending) do
        if value == content then
            for _ = 1, index do table.remove(pending, 1) end
            return true
        end
    end
    return false
end

function DropdownInput.Attach(combo, allowReselect)
    local open, close, select, destroy = combo._Open, combo._Close, combo.Select, combo.Destroy

    function combo:_Open(clearInput)
        open(self, clearInput)
        if not self.open or activeCombo == self then return end
        if activeCombo then activeCombo:_Close() end
        activeCombo = self
        if Event.KeyDown then Event.KeyDown.Subscribe(ESCAPE_SUBSCRIPTION, onKeyDown) end
    end

    function combo:_Close()
        release(self)
        if self.root and self.dropdown then close(self) end
        self.open = false
    end

    function combo:Select(entryID, triggerEvents, eventType)
        local notify = triggerEvents == true and (entryID ~= self:GetSelectedID() or allowReselect and allowReselect())
        return select(self, entryID, notify == true, eventType)
    end

    function combo:Destroy()
        release(self)
        self.open = false
        destroy(self)
    end

    combo.input:Unsubscribe(ui.Hook.ONCONTENTCHANGED)
    combo.input:Subscribe(ui.Hook.ONCONTENTCHANGED, function(_, reason, content)
        if combo.dropdown == nil then return false end
        local action = ui.InputFieldActionResult
        if reason == action.SUBMIT_ON_ESCAPE then
            if combo.open then combo:_Close() end
        elseif reason == action.SUBMIT_ON_FOCUS_LOSS then
            if combo.open and not combo.dropdown.root.isMouseOver and not combo.button.isMouseOver then combo:_Close() end
        elseif reason == action.SUBMIT then
            if combo.open then
                local query = stripInlineSprites(content)
                if query and query ~= "" then
                    combo:_Filter(query)
                    local first = combo:_FirstVisibleEntry()
                    if first then combo:Select(first.id, true) end
                end
                combo:_Close()
            end
        elseif reason == action.CONTENT_CHANGE and not consumeInputWrite(combo, content) and content == combo.input.content then
            local query = stripInlineSprites(content)
            if query ~= content then
                combo._pendingInputContents[#combo._pendingInputContents + 1] = query
                combo.input.content = query
            end
            if combo.open then combo:_Filter(query)
            else combo:_Open(false) end
        end
        return false
    end)
    return combo
end

return DropdownInput
