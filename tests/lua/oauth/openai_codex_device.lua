--[==[psi-test
expect = "ok"
env = { PSI_AUTH_FILE = "{TMP}/auth.json" }
]==]
local auth = require("psi.providers.oauth_openai_codex")
local storage = require("psi.auth_storage")
local commands = require("psi.slash_commands")
local now, polls, exchanges = 0, 0, 0
psi.time_ms = function()
  return now
end
local url = "https://auth.openai.com/"
local client = "app_EMoamEEZ73f0CkXaXp7hrann"
local access = "header."
  .. auth._debug.base64url_encode(
    '{"https://api.openai.com/auth":{"chatgpt_account_id":"test-account"}}'
  )
  .. ".signature"
local copied
require("psi.clipboard").write_osc52 = function(value)
  copied = value
end

psi.http_post = function(endpoint, headers, raw)
  if endpoint == url .. "oauth/token" then
    exchanges = exchanges + 1
    assert(headers[1] == "Content-Type: application/x-www-form-urlencoded")
    local form = auth._debug.parse_query(raw)
    assert(form.client_id == client and form.grant_type == "authorization_code")
    assert(form.code == "code+&" and form.code_verifier == "verifier")
    assert(form.redirect_uri == url .. "deviceauth/callback")
    return 200,
      psi.json_encode({ access_token = access, refresh_token = "refresh", expires_in = 3600 })
  end
  assert(headers[1] == "Content-Type: application/json")
  local body = psi.json_decode(raw)
  if endpoint == url .. "api/accounts/deviceauth/usercode" then
    assert(body.client_id == client)
    return 200, '{"device_auth_id":"private","user_code":"ABCD-1234","interval":"5"}'
  end
  assert(endpoint == url .. "api/accounts/deviceauth/token")
  assert(body.device_auth_id == "private" and body.user_code == "ABCD-1234")
  polls = polls + 1
  if polls == 1 then
    return 403, ""
  end
  if polls == 2 then
    return 404, ""
  end
  if polls == 3 then
    return 400, '{"error":{"code":"deviceauth_authorization_pending"}}'
  end
  if polls == 4 then
    return 400, '{"error":"slow_down"}'
  end
  if polls == 5 then
    return nil, "temporary failure"
  end
  return 200, '{"authorization_code":"code+&","code_verifier":"verifier"}'
end

local message = commands.handle("/login openai-codex device").payload
assert(copied == url .. "codex/device")
assert(message:find(copied, 1, true) and message:find("ABCD-1234", 1, true))
assert(message:find("/login oauth openai-codex check", 1, true))
assert(not message:find("private", 1, true) and not storage.get("openai-codex"))
for i, ms in ipairs({ 0, 5000, 10000, 15000, 25000 }) do
  now = ms
  local reply = commands.handle("/login openai-codex check").payload
  assert(not reply:find("login failed") and polls == i)
  if i <= 3 then
    assert(reply:find("waiting for approval"))
  end
  now = now + (i >= 4 and 9999 or 4999)
  assert(not auth.finish_login("check") and polls == i)
end
now = 35000
assert(commands.handle("/login oauth openai-codex check").payload:find("test-account", 1, true))
local entry = storage.get("openai-codex")
assert(entry.type == "oauth" and entry.accountId == "test-account")
assert(entry.access == access and entry.refresh == "refresh" and entry.expires > os.time() * 1000)
assert(not entry.device_auth_id and not entry.user_code)
assert(not auth.finish_login("check") and polls == 6 and exchanges == 1)
-- Switching back to the browser flow must use the local redirect and its own verifier.
local browser = assert(auth.begin_login())
psi.http_post = function(endpoint, _, raw)
  assert(endpoint == url .. "oauth/token")
  local form = auth._debug.parse_query(raw)
  assert(form.redirect_uri == "http://localhost:1455/auth/callback")
  assert(form.code == "browser" and form.code_verifier == browser.verifier)
  return 200, psi.json_encode({ access_token = access, refresh_token = "browser-refresh" })
end
assert(not auth.finish_login("code=browser&state=wrong"))
assert(auth.finish_login("code=browser&state=" .. browser.state))
assert(storage.get("openai-codex").refresh == "browser-refresh")
return "ok"
