// Exercise the CLI, including flock, with isolated stand-ins. No Hub or model traffic.
import { strict as assert } from 'node:assert';
import { spawnSync } from 'node:child_process';
import { existsSync, readFileSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { after, test } from 'node:test';

const home = mkdtempSync(join(tmpdir(), 'elden-tick-'));
after(() => rmSync(home, { recursive: true, force: true }));
const modules = join(home, '.pi/agent/npm/node_modules');
mkdirSync(join(modules, 'pi-session-registry'), { recursive: true });
writeFileSync(join(modules, 'pi-session-registry/lib.js'), `
    exports.listLivePresence = () => process.env.CASE === 'local' ? [{cwd:process.cwd()}] : [];
    exports.peerSessionPresence = rows => rows;
    exports.peersInCwd = (rows, cwd) => rows.filter(r => r.cwd === cwd);
    exports.pidAlive = () => process.env.CASE === 'still-live';
`);
writeFileSync(join(modules, 'pi-hub-client.js'), `
    exports.resolveHubEndpoint = () => ({tokenSource:'config-file'});
    exports.isLocalEndpoint = () => true;
    exports.HUB_PATHS = {sessions:'/sessions'};
    exports.hubFetchJson = async () => {
        const sessions = [{id:'other',cwd:'/other'}];
        if (process.env.CASE === 'hub' || require('fs').existsSync(process.env.HOME + '/posted'))
            sessions.push({id:'peer',cwd:process.cwd()});
        return {ok:true,body:{sessions,total:sessions.length,live:true,truncated:process.env.CASE === 'partial'}};
    };
`);
writeFileSync(join(home, 'taskboard'), `#!/bin/sh
[ "$*" = "list --cwd $PWD --json" ] || exit 7
case $CASE in
    bad) echo '{}' ;;
    doing|reserved) echo '{"ok":true,"tasks":[{"state":"'"$CASE"'"}]}' ;;
    expired|still-live) printf '{"ok":true,"tasks":[{"state":"doing","lease":{"host":"%s","expires_at":"2000-01-01T00:00:00Z"}}]}' "$(hostname)" ;;
    *) echo '{"ok":true,"tasks":[{"state":"new"}]}' ;;
esac
`, { mode: 0o700 });
writeFileSync(join(home, 'pi-peer-agent'), `#!/bin/sh
[ "$PI_SPAWN_MAX_PEERS_PER_CWD" = 1 ] || exit 8
[ "$1" = --cwd ] && [ "$2" = "$PWD" ] || exit 9
while [ "$#" -gt 0 ] && [ "$1" != --kickoff ]; do shift; done
[ "\${#2}" -ge 40 ] || exit 10
if [ "$3" = --dry-run ]; then
    echo '{"ok":true,"dryRun":true,"plan":"spawn"}'
else
    echo posted >> "$HOME/posted"
    echo '{"ok":true,"sessionId":"peer","kickoff":"posted"}'
fi
`, { mode: 0o700 });

const script = join(import.meta.dirname, 'pi-workspace-keepalive.mjs');
for (const [name, pattern, status = 0] of [
    ['local', /live=1 .registry/], ['hub', /live=1 .Hub/],
    ['doing', /tasks in flight=1/], ['reserved', /tasks in flight=1/],
    ['still-live', /tasks in flight=1/], ['expired', /would create/],
    ['bad', /incomplete taskboard/, 1], ['partial', /incomplete Hub/, 1],
    ['locked', /another tick/], ['empty', /would create/], ['create', /kickoff posted/],
]) {
    test(name, () => {
        const args = [process.execPath, script];
        if (name === 'empty' || name === 'expired') args.push('--dry-run');
        if (name === 'locked') args.unshift('flock', join(home, 'elden-workspace-keepalive.lock'));
        const result = spawnSync(args.shift(), args, {
            cwd: join(import.meta.dirname, '../..'), encoding: 'utf8', timeout: 5000,
            env: { CASE: name, HOME: home, XDG_RUNTIME_DIR: home, PATH: home + ':/usr/bin:/bin' },
        });
        assert.equal(result.status, status, result.stderr);
        assert.match(result.stdout + result.stderr, pattern);
        if (name === 'create') assert.equal(readFileSync(join(home, 'posted'), 'utf8'), 'posted\n');
        else assert.equal(existsSync(join(home, 'posted')), false);
    });
}
