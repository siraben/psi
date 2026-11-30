--[==[psi-test
expect = "2|true|false"
]==]
local rt = require("psi.tui_runtime")
-- Measure the transcript rows independently of the workspace/editor chrome.
local empty = rt._debug_chat_redraw_sequence({ { kind = "set_input", text = "" } })[1]
local snapshots = rt._debug_chat_redraw_sequence({
  { kind = "ansi", text = "first\rsecond" },
})
local snapshot = snapshots[1]

return table.concat({
  snapshot.live_rows - empty.live_rows,
  tostring(
    snapshot.output:find("first", 1, true) ~= nil and snapshot.output:find("second", 1, true) ~= nil
  ),
  tostring(snapshot.output:find("first second", 1, true) ~= nil),
}, "|")
