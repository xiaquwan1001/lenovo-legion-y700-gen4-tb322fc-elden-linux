#!/usr/bin/env node
// One tick. Never wake or reuse a live session, even if it is idle.
import { spawnSync } from 'node:child_process';
import { openSync, realpathSync } from 'node:fs';
import { createRequire } from 'node:module';
import { homedir } from 'node:os';
import { isAbsolute, join } from 'node:path';

const pi = createRequire(join(homedir(), '.pi/agent/npm/package.json'));
const { HUB_PATHS, hubFetchJson, isLocalEndpoint, resolveHubEndpoint } = pi('pi-hub-client');
const { listLivePresence, peerSessionPresence, peersInCwd } = pi('pi-session-registry/lib');
const cwd = realpathSync(join(import.meta.dirname, '..', '..'));
const dryRun = process.argv.includes('--dry-run');

function fail(reason) {
    console.error('keepalive:', reason);
    process.exit(1);
}

async function hubPeers() {
    // A Hub session token gets HTTP 200 with an intentionally empty list.
    const endpoint = resolveHubEndpoint();
    if (endpoint?.tokenSource !== 'config-file' || !isLocalEndpoint(endpoint.url)) {
        fail('full local Hub view required; run via the user service');
    }
    const { ok, body } = await hubFetchJson(endpoint, {
        apiPath: HUB_PATHS.sessions + '?live=1', timeoutMs: 10000,
    }).catch(() => fail('Hub unreachable'));
    // live is on the envelope, not necessarily on individual rows.
    if (!ok || body?.live !== true || body.truncated !== false || !Array.isArray(body.sessions)
        || body.total !== body.sessions.length || body.sessions.some(s =>
            !s?.id || typeof s.cwd !== 'string' || !isAbsolute(s.cwd))) {
        fail('incomplete Hub live snapshot');
    }
    return peersInCwd(body.sessions, cwd);
}

async function tick() {
    if (process.argv.length !== (dryRun ? 3 : 2)) fail('usage: pi-workspace-keepalive.mjs [--dry-run]');
    const runtimeDir = process.env.XDG_RUNTIME_DIR;
    if (!runtimeDir) fail('XDG_RUNTIME_DIR required');

    // Linux flock survives the helper exiting while we keep the same open fd.
    const fd = openSync(join(runtimeDir, 'elden-workspace-keepalive.lock'), 'a', 0o600);
    const lock = spawnSync('flock', ['-n', '-E', '75', '3'], { stdio: ['ignore', 'ignore', 'inherit', fd] });
    if (lock.status === 75) return 'no-op: another tick holds the lock';
    if (lock.status !== 0) fail('lock failed');

    const local = peersInCwd(peerSessionPresence(listLivePresence(), { selfPid: process.pid }), cwd);
    if (local.length) return `no-op: workspace live=${local.length} (registry)`;
    const live = await hubPeers();
    if (live.length) return `no-op: workspace live=${live.length} (Hub)`;

    // Recheck presence in the plugin just before creation. --reuse-live would send mail.
    const peer = spawnSync('pi-peer-agent', [
        '--cwd', cwd, '--source', 'auto', '--allow', '--json',
        '--goal', '继续推进本工作区已授权的待办',
        '--kickoff', '读取 AGENTS.md 与项目任务状态，按现有规则继续推进本工作区已授权的待办；上机遵守项目准入边界，完成后正常收尾。',
        ...(dryRun ? ['--dry-run'] : []),
    ], {
        cwd,
        encoding: 'utf8',
        timeout: 120000,
        env: { ...process.env, PI_SPAWN_MAX_PEERS_PER_CWD: '1' },
    });
    let result;
    try { result = JSON.parse(peer.stdout); } catch { fail('invalid pi-peer-agent response'); }
    if (result?.reason === 'too_many_peer') return 'no-op: peer appeared before creation';
    if (peer.status !== 0 || !result?.ok) fail(result?.reason || 'pi-peer-agent failed');
    if (dryRun && result.dryRun && result.plan === 'spawn') return 'workspace live=0; would create + kickoff';
    if (dryRun || result.reused || result.kickoff !== 'posted' || !result.sessionId) fail('kickoff unconfirmed');
    if (!(await hubPeers()).some(s => s.id === result.sessionId)) fail('new session not live in workspace');
    return 'created; kickoff posted; workspace live confirmed';
}

console.log(dryRun ? 'dry-run:' : 'keepalive:', await tick());
