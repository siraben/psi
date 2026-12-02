--[==[psi-test
expect = "ok"
]==]
local commands = require('psi.slash_commands')
-- Keep the fixture widest even when extensions register longer hints.
local longest = 120
for _, command in ipairs(commands.registered_commands()) do
  longest = math.max(longest, #command.name + #(command.argument_hint or '') + 2)
end
local hint = ('x'):rep(longest)
commands.register('long-hint', { argument_hint = hint, description = 'A long hint', handler = function() end })
commands.register('short-hint', { description = 'A short hint', handler = function() end })
local help = commands.help_text()
local invocation = '/long-hint ' .. hint
assert(help:find('  ' .. invocation .. '  A long hint\n', 1, true))
assert(help:find('  /short-hint' .. (' '):rep(#invocation - #'/short-hint' + 2) .. 'A short hint\n', 1, true))
return 'ok'
