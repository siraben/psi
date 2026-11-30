--[==[psi-test
expect = "ok"
cwd = "reload-removed-tool-command"
files = [
  { path = ".psi/extensions/override.lua", text = '''
return function(psi)
  local function tool(name)
    return psi.records.new_tool(name, "extension override", "", {}, {}, function()
      return psi.records.tool_success(name)
    end)
  end
  psi.tools.find("write").description = "mutated in place"
  psi.tools.register(tool("read"))
  psi.tools.register(tool("test-tool"))
  psi.commands.register("test-command", function()
    return psi.records.new_command_action("print", "test-response")
  end)
  psi.commands.register("btw", function()
    return psi.records.new_command_action("print", "override")
  end)
end
''' },
]
]==]
assert(psi.tools.find("read").description == "extension override")
assert(psi.tools.find("test-tool"))
assert(psi.commands.handle("/test-command").payload == "test-response")
assert(psi.commands.handle("/btw question").payload == "override")
local count = #psi.tools.all()
psi.commands.registered_commands() -- populate the cache before reload
psi.commands.handle("/reload")
assert(#psi.tools.all() == count)
assert(psi.commands.handle("/btw question").payload == "override")
assert(os.remove(".psi/extensions/override.lua"))
psi.tools.set_active({"read"})
psi.commands.handle("/reload")
assert(psi.tools.find("read").description ~= "extension override")
assert(psi.tools.find("write").description ~= "mutated in place")
assert(#psi.tools.all() == count - 1)
assert(not psi.tools.find("test-tool"))
assert(#psi.tools.get_active() == 1 and psi.tools.get_active()[1] == "read")
assert(psi.commands.handle("/btw question").kind == "btw")
for _, cmd in ipairs(psi.commands.registered_commands()) do
  assert(cmd.name ~= "test-command")
end
return "ok"
