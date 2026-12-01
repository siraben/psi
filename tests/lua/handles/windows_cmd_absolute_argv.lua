--[==[psi-test
expect = "ok"
windows_only = true
]==]
-- This fixture exercises CreateProcess only on Windows, not OS simulation.
local root = assert(os.getenv('SystemRoot'), 'Native Windows runner needs SystemRoot')
local cmd = root .. '\\System32\\cmd.exe'
assert(psi.file_type(cmd) == 'file', 'SystemRoot does not contain cmd.exe')
local missing = cmd .. '\\cmd.exe' -- A regular file cannot contain this child.
local missing_handle = psi.process_begin_argv({ missing, '/d', '/c', 'echo wrong executable' })
assert(not missing_handle, 'An invalid absolute cmd.exe path must not fall back to ComSpec')
local child = assert(psi.process_begin_argv({ cmd, '/d', '/c', 'echo absolute cmd fixture & exit /b 7' }))
local deadline = psi.time_ms() + 5000
while true do
  local _, done = psi.process_poll(child, 25)
  if done then break end
  if psi.time_ms() >= deadline then
    psi.process_terminate(child)
    error('Explicit cmd.exe did not exit')
  end
end
local result = psi.process_finish(child)
assert(result.status == 7 and result.output:find('absolute cmd fixture', 1, true))
return 'ok'
