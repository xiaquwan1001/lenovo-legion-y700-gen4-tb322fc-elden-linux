import { type ExtensionAPI, isToolCallEventType } from "@earendil-works/pi-coding-agent";
import * as fs from "node:fs";
import * as os from "node:os";
import * as path from "node:path";

/**
 * upstream-gate: 拦截直接向外投递上游 issue/PR/MR/邮件 的 bash 命令。
 * 规则：必须存在近 4h 内 rc=0 的 upstream-gate receipt（由 `upstream-gate check` 产出），
 *       且 kind/repo 与命令匹配；否则 block 并给出下一步命令。
 * 显式旁路：命令里带 UPSTREAM_GATE_BYPASS=1（会放行，不做拦截）。
 */

const RECEIPT_DIR = path.join(os.homedir(), ".pi", "agent", "state", "upstream-gate", "receipts");
const TTL_MS = 4 * 60 * 60 * 1000;

type Receipt = {
  schema?: string;
  generated_at?: string;
  ttl_until?: string;
  channel?: string;
  kind?: string;
  repo?: string;
  rc?: number;
  strict?: boolean;
  draft_sha256?: string;
};

const ACCEPTED_SCHEMAS = new Set(["upstream-gate/receipt/1", "cross-project-gate/receipt/1"]);

type PostRule = { name: string; re: RegExp; kinds: string[] };

const POST_RULES: PostRule[] = [
  { name: "gh pr create", re: /\bgh\s+pr\s+create\b/, kinds: ["pr", "mr"] },
  { name: "gh issue create", re: /\bgh\s+issue\s+create\b/, kinds: ["issue"] },
  { name: "gh pr comment", re: /\bgh\s+pr\s+comment\b/, kinds: ["reply"] },
  { name: "gh issue comment", re: /\bgh\s+issue\s+comment\b/, kinds: ["reply"] },
  { name: "glab mr create", re: /\bglab\s+mr\s+create\b/, kinds: ["mr", "pr"] },
  { name: "glab issue create", re: /\bglab\s+issue\s+create\b/, kinds: ["issue"] },
  { name: "glab mr note/comment", re: /\bglab\s+mr\s+note\b|\bglab\s+mr\s+comment\b/, kinds: ["reply"] },
  { name: "glab issue note/comment", re: /\bglab\s+issue\s+note\b|\bglab\s+issue\s+comment\b/, kinds: ["reply"] },
  // gh api / glab api 的 POST/PUT/PATCH（发 issue/PR/评论）
  {
    name: "gh api POST",
    re: /\bgh\s+api\b.*(?:^|\s)(?:-X|--method)[=\s]+(?:POST|PUT|PATCH)\b/,
    kinds: ["issue", "pr", "mr", "reply"],
  },
  {
    name: "glab api POST",
    re: /\bglab\s+api\b.*(?:^|\s)(?:-X[=\s]+|--method[=\s]+|(?:-f|--field)\s+\w+=).*(?:issues|merge_requests|notes)\b/,
    kinds: ["issue", "pr", "mr", "reply"],
  },
  { name: "git send-email", re: /(?:^|[;&|]\s*|\bthen\s+|\bdo\s+|\$\(\s*)(?:bash\s+-c\s+["']?)?git\s+send-email\b/, kinds: ["patch", "cover", "reply"] },
  // Y700 真实发信入口（内部再调 git send-email，工具层正则看不到内部）
  { name: "send-gate.sh send", re: /(?:^|[;&|]\s*|\bthen\s+|\bdo\s+)(?:bash\s+)?(?:\S*\/)?send-gate\.sh\s+send\b|(?:^|[;&|]\s*)(?:bash\s+)?(?:\S*\/)?send\/gate\.sh\s+send\b/, kinds: ["patch", "cover"] },
];

function isDryRun(cmd: string): boolean {
  return /(?:^|\s)(--help|-h|--dry-run|--dry_run)(?:\s|$)/.test(cmd);
}

function parseRepo(cmd: string, ruleName: string): string {
  // -R owner/name / --repo owner/name / --repo=owner/name
  const m = cmd.match(/(?:-R|--repo)[=\s]+["']?([A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+)/);
  if (m) return m[1];
  // URL: github.com/owner/name or gitlab.../owner/name
  const u = cmd.match(/https?:\/\/[^/\s]+\/([A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+)/);
  if (u) return u[1].replace(/\.git$/, "");
  // 对于 comment 命令可能是 URL 也是上面的形式；fallback 空
  void ruleName;
  return "";
}

function normRepo(s: string): string {
  return (s || "").toLowerCase().replace(/\.git$/, "").replace(/\/+$/, "");
}

function repoMatches(receiptRepo: string, cmdRepo: string): boolean {
  if (!receiptRepo || !cmdRepo) return true; // 单边缺失时只按 kind/时效判
  const a = normRepo(receiptRepo);
  const b = normRepo(cmdRepo);
  return a === b || b.endsWith("/" + a) || a.endsWith("/" + b);
}

function loadValidReceipts(now: number, cmdRepo: string, kinds: string[]): Receipt[] {
  let files: string[] = [];
  try {
    files = fs.readdirSync(RECEIPT_DIR).filter((f) => f.endsWith(".json") && f !== "latest.json");
  } catch {
    return [];
  }
  const ok: Receipt[] = [];
  for (const f of files) {
    let r: Receipt;
    try {
      r = JSON.parse(fs.readFileSync(path.join(RECEIPT_DIR, f), "utf8")) as Receipt;
    } catch {
      continue;
    }
    if (!r.schema || !ACCEPTED_SCHEMAS.has(r.schema)) continue;
    if (r.rc !== 0) continue;
    const ttl = r.ttl_until ? Date.parse(r.ttl_until) : Date.parse(r.generated_at || "") + TTL_MS;
    if (!Number.isFinite(ttl) || now > ttl) continue;
    if (r.kind && !kinds.includes(r.kind)) continue;
    if (!repoMatches(r.repo || "", cmdRepo)) continue;
    ok.push(r);
  }
  return ok;
}

export default function (pi: ExtensionAPI) {
  pi.on("tool_call", async (event) => {
    if (!isToolCallEventType("bash", event)) return;
    const cmd = String(event.input?.command || "");
    if (!cmd || isDryRun(cmd)) return;
    if (/UPSTREAM_GATE_BYPASS=1\b/.test(cmd)) return;

    const rule = POST_RULES.find((r) => r.re.test(cmd));
    if (!rule) return;

    const repo = parseRepo(cmd, rule.name);
    const valid = loadValidReceipts(Date.now(), repo, rule.kinds);
    if (valid.length > 0) return;

    const repoArg = repo || "OWNER/NAME";
    const kindArg = rule.kinds[0];
    return {
      block: true,
      reason:
        `upstream-gate: 拦截 "${rule.name}"（无近 4h 内通过门禁的 receipt）。\n` +
        `先跑：upstream-gate prefs --repo ${repoArg}（看真人偏好）\n` +
        `再跑：upstream-gate check --draft <草稿> --channel github|gitlab|kernel-mail --kind ${kindArg} ` +
        `--repo ${repoArg} --placement "..." --motivation "..." --env "上游版本/commit + OS/设备" ` +
        `--repro "最小复现" --changes "改动面" --dedup-evidence <dedup.json> ` +
        `--channel-evidence <probe.json> --flood-evidence <flood.json>\n` +
        `（规则 U1–U25；流程见技能 upstream-contribution-gate；确需旁路在命令前加 UPSTREAM_GATE_BYPASS=1）`,
    };
  });
}
