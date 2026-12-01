--[==[psi-test
expect = "ok"
]==]
local sched = require('psi.sched')
local original_proc, original_http = sched.resolvers.proc, sched.resolvers.http
local waits = {}
local function resolve(req)
  waits[#waits + 1] = ('%s:%d'):format(req.kind, req.ms)
  return req.h, true
end
sched.resolvers.proc, sched.resolvers.http = resolve, resolve
local results = sched.run_all({
  function()
    local handle, done = sched.proc_poll('first', 0)
    assert(handle == 'first' and done)
    return true
  end,
  function()
    assert(sched.http_poll('second', 2) == 'second')
    assert(sched.http_poll('second', 100) == 'second')
    return true
  end,
})
sched.resolvers.proc, sched.resolvers.http = original_proc, original_http
assert(table.concat(waits, ',') == 'proc:0,http:2,http:20', table.concat(waits, ','))
assert(results[1].ok and results[1].values[1] and results[2].ok and results[2].values[1])
return 'ok'
