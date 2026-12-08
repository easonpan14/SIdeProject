// 資料庫測試：在本機用 PGlite（Node 版 PostgreSQL）模擬 Supabase，執行 migration 與測試
//
// 用法（在 yuewang-volleyball/ 底下）：
//   npm run test:db
//
// 檔案依序執行：
//   一般 .sql       直接執行（migration、示範資料、測試用帳號）
//   .test.sql       每個「-- @test 名稱 => 預期結果」是一個測試，在交易中執行後還原
//                   預期結果：ok（成功）、ok <JSON 片段>（成功且結果包含該片段）、error:<錯誤碼>
//
// 模擬的 Supabase 部分：auth.users、auth.uid()、anon / authenticated 兩個角色
// 測試時用 set local role 與 request.jwt.claim.sub 切換「目前登入的人」。
import { PGlite } from '@electric-sql/pglite';
import { btree_gist } from '@electric-sql/pglite/contrib/btree_gist';
import { readFileSync } from 'node:fs';

const [,, ...files] = process.argv;
const db = new PGlite({ extensions: { btree_gist } });

const stub = `
create schema if not exists extensions;
create schema if not exists auth;
create role anon nologin; create role authenticated nologin;
grant usage on schema public, auth, extensions to anon, authenticated;
alter default privileges in schema public grant all on tables to anon, authenticated;
alter default privileges in schema public grant all on sequences to anon, authenticated;
alter default privileges in schema public grant execute on functions to anon, authenticated;
create table auth.users (id uuid primary key, email text);
create function auth.uid() returns uuid language sql stable as $$
  select nullif(coalesce(current_setting('request.jwt.claim.sub', true),
    (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')), '')::uuid $$;
grant execute on function auth.uid() to anon, authenticated;
`;
await db.exec(stub);
for (const f of files) {
  const sql = readFileSync(f, 'utf8');
  if (f.endsWith('.test.sql')) {
    // run statement blocks separated by lines '-- @test name' ; expect 'ok' or 'error:CODE'
    const blocks = sql.split(/^-- @test /m).slice(1);
    let pass = 0, fail = 0;
    for (const b of blocks) {
      const [head, ...rest] = b.split('\n');
      const body = rest.join('\n');
      const m = head.match(/^(.*?)\s*=>\s*(.*)$/);
      const name = m[1], expect = m[2].trim();
      let got;
      try {
        const res = await db.exec('begin;' + body + '; ');
        const last = res[res.length - 1];
        got = 'ok ' + JSON.stringify(last?.rows ?? []);
      } catch (e) { got = 'error:' + (e.code || e.message); }
      try { await db.exec('rollback;'); } catch {}
      await db.exec("reset role; select set_config('request.jwt.claim.sub','',false);");
      const ok = expect.startsWith('error:') ? got.startsWith(expect) : got.startsWith('ok') && (expect === 'ok' || got.includes(expect.replace(/^ok\s*/, '')));
      ok ? pass++ : fail++;
      console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}  => ${got.slice(0, 200)}`);
    }
    console.log(`\n${pass} passed, ${fail} failed`);
  } else {
    try { await db.exec(sql); console.log('loaded', f.split('/').pop()); }
    catch (e) { console.log('ERROR in', f, e.message, e.position ?? ''); process.exit(1); }
  }
}
