end
end
end
end
task.wait(0.6)
end
end
end
if not watching then
status.Text = "Nothing to buy: tick a kind and something in its list"
task.wait(0.5)
end
end
end)
-- ═══════════════════════════════════════════════════════════════════════
-- AUTO SAVE + FIRST LAYOUT + SELF CHECKS
-- ═══════════════════════════════════════════════════════════════════════
task.defer(fit)
win:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
if win.Visible then fit() end
end)
task.spawn(function()
while gui.Parent do
saveSettings(false)
task.wait(2)
end
end)
-- Save immediately after minimizing too.
minimize.MouseButton1Click:Connect(function()
saveSettings(false)
end)
assert(
parseNumber("2.5k") == 2500
and parseNumber("1T") == 1e12
and parseNumber("1Qi") == 1e18
and math.abs(parseNumber("2Tg") / 2e93 - 1) < 1e-9
and parseNumber("abc") == nil,
"parseNumber broken"
)
do
local oldMode, oldPct, oldAdd = settings.markupMode, settings.markupPct, settings.markupAdd
settings.markupPct, settings.markupAdd = 20, 5
settings.markupMode = "pct"
assert(sellPrice(100) == 120, "sellPrice % broken")
settings.markupMode = "add"
assert(sellPrice(100) == 105, "sellPrice + broken")
settings.markupMode, settings.markupPct, settings.markupAdd = oldMode, oldPct, oldAdd
end
print("[HOC NOC] MARKET SNIPER loaded successfully.")
print("[HOC NOC] Hotkey: RightControl | Minimize: HOC icon | Profile: " .. tostring(storageFile or "unavailable"))
