--[==[psi-test
expect = "ok"
env = { PSI_AUTH_FILE = "{TMP}/auth.json" }
]==]
local auth = require("psi.providers.oauth_openai_codex")
local commands = require("psi.slash_commands")
local storage = require("psi.auth_storage")
require("psi.clipboard").write_osc52 = function()
  return false
end
local now, calls = 0, 0
psi.time_ms = function()
  return now
end
local status, response
psi.http_post = function(endpoint)
  calls = calls + 1
  if endpoint == "https://auth.openai.com/oauth/token" then
    return 400, "private exchange error"
  end
  return status, response
end

local function start()
  return commands.handle("/login oauth openai-codex device").payload
end
status, response = 404, "private"
assert(start():find("browser login") and calls == 1)
status = 200
for _, body in ipairs({
  "not-json",
  '{"device_auth_id":"private","user_code":"BAD\\nCODE","interval":5}',
  '{"device_auth_id":"private","user_code":"CODE","interval":-1}',
  '{"user_code":"CODE","interval":5}',
}) do
  response = body
  local result = start()
  assert(result:find("login failed") and not result:find("private"))
  assert(not auth.finish_login("check"))
end

local valid = '{"device_auth_id":"private","user_code":"CODE","interval":5}'
response = valid
assert(start():find("CODE"))
local before = calls
assert(not auth.finish_login("paste") and calls == before)
now = 900000
local ok, msg = auth.finish_login("check")
assert(not ok and msg:find("expired") and calls == before)
assert(start():find("CODE"))
assert(auth.begin_login().verifier)
assert(not auth.finish_login("check") and calls == before + 1)
for _, result in ipairs({
  { 400, '{"error":"access_denied","message":"private"}' },
  { 200, '{"authorization_code":"private"}' },
  { 200, '{"authorization_code":"private","code_verifier":"verifier"}' },
}) do
  status, response = 200, valid
  assert(start():find("CODE"))
  status, response = result[1], result[2]
  ok, msg = auth.finish_login("check")
  assert(not ok and not msg:find("private"))
  before = calls
  assert(not auth.finish_login("check") and calls == before)
  assert(not storage.get("openai-codex"))
end
return "ok"
