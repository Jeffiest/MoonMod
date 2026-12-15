-- RS-03 Soft reset: hold L1+L2+R1+R2+Select+Start for 2 seconds to return to the title.
-- Enhanced: CheatCodes.cs:128-144 (polled every 50 ms, Sleep(2000), checked again; the changelog says 3 s, the code wins).
-- Op: game.return_to_title (E3), input.state through E.pad.
local B = E.pad.BTN
local ALL = B.L1 | B.L2 | B.R1 | B.R2 | B.Select | B.Start

E.feature("soft_reset", {"game.return_to_title", "input.state"}, function()
  local waiting = false
  E.every(E.ms(50), function()
    if waiting then return end
    if not E.pad.down("Start") then return end                  -- one read first
    if E.pad.mask() == ALL then
      waiting = true
      E.after(E.ms(2000), function()
        waiting = false
        if E.pad.mask() == ALL then E.call("game.return_to_title", {}) end
      end)
    end
  end)
end)
