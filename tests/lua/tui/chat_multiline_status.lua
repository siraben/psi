--[==[psi-test
expect = "ok"
]==]
local rt = require("psi.tui_runtime")
local frames = rt._debug_chat_redraw_sequence({
  { kind = "status", is_error = true, text = 'auth failed (401): {\n  "error": "expired"\r\n}' },
  { kind = "set_input", text = "/l" },
  { kind = "set_input", text = "/login" },
})
local previous_rows = 0
for _, frame in ipairs(frames) do
  assert(frame.output:find("auth failed (401)", 1, true))
  assert(frame.output:find("expired", 1, true))
  local _, breaks = frame.output:gsub("\n", "")
  -- When completions shrink, the renderer also clears the old tail rows.
  local painted_rows = math.max(previous_rows, frame.live_rows)
  assert(breaks == painted_rows - 1, "status added untracked terminal rows")
  previous_rows = frame.live_rows
end
return "ok"
