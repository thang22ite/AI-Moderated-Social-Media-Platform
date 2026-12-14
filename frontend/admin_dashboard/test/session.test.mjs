import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { transpileModule, ModuleKind, ScriptTarget } from 'typescript';

const source = readFileSync(new URL('../src/services/apiClient.ts', import.meta.url), 'utf8');
const { outputText } = transpileModule(source.replace('import.meta.env.VITE_API_URL', 'undefined'), {
  compilerOptions: { module: ModuleKind.ESNext, target: ScriptTarget.ES2022 },
});
const moduleUrl = 'data:text/javascript;base64,' + Buffer.from(outputText).toString('base64');
const { apiRequest, authApi } = await import(moduleUrl);

function storage(entries = []) {
  const values = new Map(entries);
  return {
    getItem: key => values.get(key) ?? null,
    setItem: (key, value) => values.set(key, value),
    removeItem: key => values.delete(key),
  };
}

for (const mode of ['memory', 'reload', 'switch', 'legacy']) {
  test(`rotation with a failed write: ${mode}`, async () => {
    const client = await import(moduleUrl + '#' + mode);
    const initial = { access_token:'old', refresh_token:'r', user:{id:'one'} };
    globalThis.localStorage = storage();
    globalThis.sessionStorage = storage();
    if (mode === 'legacy') {
      localStorage.setItem('admin_token', 'old');
      localStorage.setItem('admin_refresh_token', 'r');
      localStorage.setItem('admin_user', JSON.stringify(initial.user));
    } else {
      client.saveAdminSession(initial);
    }
    const save = localStorage.setItem;
    const fail = () => { throw new DOMException('full', 'QuotaExceededError'); };
    localStorage.setItem = fail;
    if (mode === 'memory') sessionStorage.setItem = fail;
    const pairs = [];
    globalThis.fetch = async (url, options) => {
      if (url.endsWith('/refresh')) {
        return Response.json({data:{access_token:'new',refresh_token:'rotated'}});
      }
      pairs.push([options.headers.Authorization, JSON.parse(options.body).refresh_token]);
      return pairs.length === 1 ? Response.json({}, {status:401}) : Response.json({data:{logged_out:true}});
    };
    await assert.rejects(client.authApi.logout(), /Không thể lưu phiên/);
    assert.equal(client.getAdminSession().refresh_token, 'rotated');
    if (mode === 'switch') {
      localStorage.setItem = save;
      client.saveAdminSession({access_token:'two',refresh_token:'r2',user:{id:'two'}});
    }
    const retry = mode === 'reload' ? await import(moduleUrl + '#afterReload') : client;
    await retry.authApi.logout();
    assert.deepEqual(pairs, [['Bearer old','r'], mode === 'switch' ? ['Bearer two','r2'] : ['Bearer new','rotated']]);
    assert.equal(retry.getAdminSession(), null);
    assert.equal(sessionStorage.getItem('admin_session'), null);
  });
}

test('legacy session rotates in one write and survives reload', async () => {
  const client = await import(moduleUrl + '#legacy-success');
  globalThis.localStorage = storage([['admin_token','old'],['admin_refresh_token','r'],['admin_user','{"id":"one"}']]);
  globalThis.sessionStorage = storage();
  const writes = [];
  const set = localStorage.setItem;
  localStorage.setItem = (key, value) => {
    writes.push(key);
    if (key === 'admin_token' || key === 'admin_refresh_token') throw new Error('split write');
    set(key, value);
  };
  globalThis.fetch = async (url, options) => {
    if (url.endsWith('/refresh')) return Response.json({data:{access_token:'new',refresh_token:'next'}});
    return options.headers.Authorization === 'Bearer new' ? Response.json({data:{ok:true}}) : Response.json({}, {status:401});
  };
  await client.apiRequest('/admin/dashboard/stats');
  assert.deepEqual(writes, ['admin_session']);
  assert.equal(localStorage.getItem('admin_refresh_token'), null);
  const reopened = await import(moduleUrl + '#legacy-reopened');
  assert.deepEqual(reopened.getAdminSession(), {access_token:'new',refresh_token:'next',user:{id:'one'}});
});

for (const first of ['logout', 'refresh']) {
  test(`${first} starts first and logout revokes the last pair`, async () => {
    const store = new Map([['admin_token', 'old'], ['admin_refresh_token', 'r']]);
    globalThis.localStorage = {
      getItem: key => store.get(key),
      setItem: (key, value) => store.set(key, value),
      removeItem: key => store.delete(key),
    };
    let unblock, signal;
    const gate = new Promise(resolve => { unblock = resolve; });
    const started = new Promise(resolve => { signal = resolve; });
    const revoked = [];
    let rotations = 0;
    globalThis.fetch = async (url, options) => {
      if (url.endsWith('/refresh')) {
        rotations++;
        if (first === 'refresh') { signal(); await gate; }
        return Response.json({data:{access_token:'new', refresh_token:'next'}});
      }
      if (url.endsWith('/logout')) {
        revoked.push(JSON.parse(options.body).refresh_token);
        if (first === 'logout') { signal(); await gate; }
        return Response.json({data:{logged_out:true}});
      }
      return options.headers.Authorization === 'Bearer new'
        ? Response.json({data:{ok:true}}) : Response.json({}, {status:401});
    };
    const stats = () => apiRequest('/admin/dashboard/stats').catch(() => null);
    const logout = () => authApi.logout();
    const a = first === 'logout' ? logout() : stats();
    await started;
    const b = first === 'logout' ? stats() : logout();
    await new Promise(resolve => setImmediate(resolve));
    unblock();
    await Promise.all([a, b]);
    assert.equal(rotations, first === 'logout' ? 0 : 1);
    assert.deepEqual(revoked, [first === 'logout' ? 'r' : 'next']);
  });
}

for (const endpoint of ['/admin/dashboard/stats', '/auth/logout']) {
  for (const failure of [500, 'timeout', 401, 403]) {
    test(`${endpoint} refresh ${failure}`, async () => {
      const store = new Map([['admin_user','{"id":"one"}'], ['admin_token','old'], ['admin_refresh_token','r']]);
      globalThis.localStorage = {
        getItem: key => store.get(key),
        setItem: (key, value) => store.set(key, value),
        removeItem: key => store.delete(key),
      };
      globalThis.window = { location: { pathname:'/dashboard', href:'/dashboard' } };
      let retry = false;
      globalThis.fetch = async (url, options) => {
        if (url.endsWith('/refresh')) {
          assert.ok(options.signal);
          if (retry) return Response.json({data:{access_token:'new', refresh_token:'next'}});
          if (failure === 'timeout') throw new DOMException('timeout', 'TimeoutError');
          return Response.json({}, {status:failure});
        }
        if (options.headers.Authorization !== 'Bearer new') return Response.json({}, {status:401});
        if (endpoint === '/auth/logout') assert.equal(JSON.parse(options.body).refresh_token, 'next');
        return Response.json({data: endpoint === '/auth/logout' ? {logged_out:true} : {ok:true}});
      };
      const request = () => endpoint === '/auth/logout'
        ? authApi.logout() : apiRequest(endpoint);
      await assert.rejects(request());
      const rejected = failure === 401 || failure === 403;
      assert.equal(store.size, rejected ? 0 : 3);
      assert.equal(window.location.href, rejected ? '/login' : '/dashboard');
      if (!rejected) {
        retry = true;
        assert.deepEqual(await request(), endpoint === '/auth/logout' ? undefined : {ok:true});
      }
    });
  }
}
