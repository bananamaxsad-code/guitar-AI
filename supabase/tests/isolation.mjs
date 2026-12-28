// Offline PostgreSQL integration test. The three roles and auth.uid() stub
// reproduce the ownership boundary without needing a remote Supabase project.
import { PGlite } from '@electric-sql/pglite';
import { readFileSync } from 'node:fs';
import assert from 'node:assert/strict';
const db=new PGlite();
const a='00000000-0000-4000-8000-000000000001', b='00000000-0000-4000-8000-000000000002';
const id='00000000-0000-4000-8000-000000000003';
await db.exec(`create role authenticated; create role anon; create role service_role bypassrls;
create schema auth; create table auth.users(id uuid primary key);
create function auth.uid() returns uuid language sql stable as $$
 select current_setting('fixture.uid')::uuid; $$;
grant usage on schema auth to authenticated;
insert into auth.users values ('${a}'),('${b}');`);
// Reproduce inherited grants on projects created with permissive defaults.
await db.exec('alter default privileges in schema public grant all on tables to anon,authenticated;');
for(const f of ['001_initial','002_session_integrity','003_api_grants']){
  const sql=readFileSync('supabase/migrations/'+f+'.sql','utf8');
  // gen_random_uuid is built into current Postgres.
  await db.exec(sql.replace('create extension if not exists pgcrypto;',''));
}
const grants=await db.query(`select grantee,table_name,privilege_type
  from information_schema.table_privileges
  where table_schema='public' and grantee in ('anon','authenticated','PUBLIC')`);
assert.equal(grants.rows.length,46);
for(const {grantee,table_name,privilege_type} of grants.rows){
  assert.equal(grantee,'authenticated');
  assert.notEqual(table_name,'coach_limits');
  const catalog=['learning_modules','lessons','lesson_exercises','chords','chord_voicings','achievements'];
  assert.ok((catalog.includes(table_name)?['SELECT']:['SELECT','INSERT','UPDATE','DELETE']).includes(privilege_type));
}
await db.exec('set role anon;');
await assert.rejects(db.exec('select * from public.profiles'),{code:'42501'});
await db.exec(`reset role; set role authenticated; set fixture.uid='${a}';
insert into profiles(id) values ('${a}');
insert into practice_sessions(id,user_id,lesson_slug) values ('${id}','${a}','meet');
insert into practice_sessions(id,user_id,lesson_slug) values ('${id}','${a}','meet') on conflict do nothing;
insert into instruments(id,user_id,name,guitar_type) values ('${id}','${a}','fixture','acoustic');`);
assert.equal((await db.query('select * from practice_sessions')).rows.length,1);
await db.exec(`set fixture.uid='${b}'; insert into profiles(id) values ('${b}');`);
assert.equal((await db.query('select * from practice_sessions')).rows.length,0);
for(const query of [
  `insert into exercise_attempts(user_id,session_id,verdict) values ('${b}','${id}','x')`,
  `insert into feedback_events(user_id,session_id,source) values ('${b}','${id}','audio')`,
  `insert into calibration_profiles(user_id,instrument_id,corners) values ('${b}','${id}','[]')`
]) await assert.rejects(db.exec(query),{code:'23503'});
await assert.rejects(db.exec(`insert into practice_sessions(user_id) values ('${a}')`),{code:'42501'});
await assert.rejects(db.exec(`select consume_coach_request('${b}')`),{code:'42501'});
await db.exec('reset role; set role service_role;');
for(let i=0;i<9;i++){
  const result=await db.query(`select consume_coach_request('${a}') as allowed`);
  assert.equal(result.rows[0].allowed,i<8);
}
await db.exec(`reset role; delete from auth.users where id='${a}';`);
assert.equal((await db.query('select * from practice_sessions')).rows.length,0);
await db.close();
console.log('PASS: migrations, RLS visibility, ownership, idempotency, throttling and deletion');
