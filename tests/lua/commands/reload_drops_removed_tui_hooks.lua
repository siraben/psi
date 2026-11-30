--[==[psi-test
expect = "1"
cwd = "reload-removed-tui-hooks"
files = [
  { path = ".psi/extensions/hook.lua", text = '''
return function(psi)
  psi.tui.register_startup_hook("removed-test", function()
    psi._startup_hits = (psi._startup_hits or 0) + 1
  end)
  psi.tui.register_command_action_handler("removed-test", function() return true end)
end
''' },
]
]==]
local commands = require("psi.slash_commands")
local action = { kind = "removed-test" }
assert(psi.tui.handle_command_action(action))
psi.tui.run_startup_hooks()
assert(os.remove(".psi/extensions/hook.lua"))
commands.handle("/reload")
assert(not psi.tui.handle_command_action(action))
return tostring(psi._startup_hits)
