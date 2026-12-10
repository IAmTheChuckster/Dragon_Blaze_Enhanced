-- Dragon Blaze Enhanced: adds button 4 (autofire) to standard MAME.
--
--   mame dragnblz -autoboot_script dragnblz_button4.lua -autoboot_delay 0
--
-- Needs the patched dragnblz.zip from the Dragon Blaze Enhanced patcher.
-- To change the controls, edit these. MAME input names, joined with OR.
local P1_BUTTON4 = "KEYCODE_LSHIFT OR JOYCODE_1_BUTTON4"
local P2_BUTTON4 = "KEYCODE_W OR JOYCODE_2_BUTTON4"

local machine = manager.machine
local input = machine.input
local p1 = input:seq_from_tokens(P1_BUTTON4)
local p2 = input:seq_from_tokens(P2_BUTTON4)
local held = 0

-- The patched game reads button 4 from bits MAME leaves unused in the input
-- port at 0x03000000: bit 8 = player 1, bit 9 = player 2, active low.
-- (These are globals so MAME doesn't garbage-collect them.)
dragnblz_tap = machine.devices[":maincpu"].spaces["program"]:install_read_tap(
    0x03000000, 0x03000003, "button4",
    function(offset, data, mask) return data & ~held end)

dragnblz_frame = emu.add_machine_frame_notifier(function()
    held = (input:seq_pressed(p1) and 0x100 or 0) | (input:seq_pressed(p2) and 0x200 or 0)
end)

print("Dragon Blaze Enhanced: button 4 ready")
