// Read-only smoke test. Never request an email or send a session token.
import assert from 'node:assert/strict';

const { SUPABASE_URL: url, SUPABASE_PUBLISHABLE_KEY: apikey } = process.env;
assert.ok(/^https:\/\/[a-z0-9]+\.supabase\.co$/.test(url ?? ''), 'Expected a hosted project URL');
assert.ok(apikey?.startsWith('sb_publishable_'), 'Use the public client key');

async function request(path, method = 'GET') {
  const res = await fetch(url + path, {
    method,
    redirect: 'error',
    headers: { apikey, 'content-type': 'application/json' },
    signal: AbortSignal.timeout(20000),
    body: method === 'POST' ? '{}' : undefined,
  });
  console.log(method, path, res.status);
  return res;
}

const settings = await request('/auth/v1/settings');
assert.equal(settings.status, 200);
const auth = await settings.json();
assert.equal(auth.external.email, true);
assert.equal(auth.disable_signup, false);
assert.equal(auth.mailer_autoconfirm, false);
for (const table of ['profiles', 'practice_sessions', 'coach_limits']) {
  const column = table === 'profiles' ? 'id' : 'user_id';
  const response = await request(`/rest/v1/${table}?select=${column}&limit=0`);
  assert.ok([401, 403].includes(response.status), 'Guest must have no table grants');
  assert.equal((await response.json()).code, '42501');
}
for (const path of ['guitar-coach', 'guitar-coach/erase']) {
  const response = await request('/functions/v1/' + path, 'POST');
  assert.equal(response.status, 401);
  assert.equal((await response.json()).error, 'auth');
}
console.log('PASS: email settings, guest access restrictions and function authentication');
