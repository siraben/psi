--[==[psi-test
expect = "ok"
]==]
local agent = require("psi.agent_session")
local runtime = require("psi.agent_session_runtime").new({})
agent.run_turn = function()
  return false
end
local ok, detail, result = runtime:turn("missing detail")
assert(not ok and not result.crashed and detail == "provider request failed")
agent.run_turn = function()
  return false, "aborted"
end
ok, detail, result = runtime:turn("cancel")
assert(not ok and not result.crashed and detail == "aborted")
agent.run_turn = function()
  error("turn crash sentinel")
end
ok, detail, result = runtime:turn("crash")
assert(not ok and result.crashed and detail:find("turn crash sentinel", 1, true))
return "ok"
