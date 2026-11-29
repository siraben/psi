--[==[psi-test
expect = "ok"
]==]
local render = require("psi.tui_runtime")._debug_streaming_assistant_rendered
local paragraphs = { "first\n\n", "second\n\n", "third\n", "\nfourth", " **bold**", "\n\n" }
assert(render(paragraphs, true) == render(paragraphs))
local controls = { "first\n\nsecond", "\n\nthird", "\27]0;hidden", "\7visible\r", "\nfinal" }
assert(render(controls, true) == render(controls))
assert(not render(controls, true):find("hidden", 1, true))
return "ok"
