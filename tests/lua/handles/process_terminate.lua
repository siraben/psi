--[==[psi-test
expect = "ok"
]==]
-- Ordinary child handles do not depend on the optional MCP stdio API.
local handle = assert(psi.process_begin_argv({ "sleep", "10" }))
assert(psi.process_terminate(handle))
local result = psi.process_finish(handle)
assert(result.status == 130, "expected cancellation status")
assert(psi.process_terminate(handle), "terminating a finished handle should be harmless")
return "ok"
