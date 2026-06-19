import assert from "node:assert/strict";
import { mkdtemp, writeFile } from "node:fs/promises";
import { join } from "node:path";
import { tmpdir } from "node:os";
import test from "node:test";

import {
  buildUsageSnapshot,
  parseCollectorArgs,
  parseClaudeJsonlFiles,
  parseClaudeUsageJson,
  parseCodexRateLimitLogBody,
  parseCodexJsonlFiles,
} from "./usage-collector.mjs";

async function writeJsonl(name, rows) {
  const dir = await mkdtemp(join(tmpdir(), "vibe-radar-"));
  const file = join(dir, name);
  await writeFile(file, rows.map((row) => JSON.stringify(row)).join("\n"), "utf8");
  return file;
}

test("Claude JSONL usage is deduped by assistant message id and grouped by day", async () => {
  const usage = {
    input_tokens: 100,
    cache_creation_input_tokens: 20,
    cache_read_input_tokens: 300,
    output_tokens: 40,
  };
  const file = await writeJsonl("claude.jsonl", [
    {
      type: "assistant",
      timestamp: "2026-06-19T06:10:00.000Z",
      message: { id: "msg_1", model: "claude-sonnet-4-20250514", usage },
    },
    {
      type: "assistant",
      timestamp: "2026-06-19T06:10:01.000Z",
      message: { id: "msg_1", model: "claude-sonnet-4-20250514", usage },
    },
    {
      type: "assistant",
      timestamp: "2026-06-20T06:12:00.000Z",
      message: {
        id: "msg_2",
        model: "claude-sonnet-4-20250514",
        usage: {
          input_tokens: 7,
          cache_creation_input_tokens: 0,
          cache_read_input_tokens: 0,
          output_tokens: 3,
        },
      },
    },
  ]);

  const result = await parseClaudeJsonlFiles([file]);

  assert.equal(result.record_count, 2);
  assert.equal(result.duplicate_count, 1);
  assert.equal(result.total_tokens, 470);
  assert.deepEqual(result.daily_usage["2026-06-19"], {
    input_tokens: 100,
    cache_creation_input_tokens: 20,
    cache_read_input_tokens: 300,
    output_tokens: 40,
    total_tokens: 460,
    record_count: 1,
  });
  assert.deepEqual(result.daily_usage["2026-06-20"], {
    input_tokens: 7,
    cache_creation_input_tokens: 0,
    cache_read_input_tokens: 0,
    output_tokens: 3,
    total_tokens: 10,
    record_count: 1,
  });
  assert.deepEqual(result.hourly_usage["14"], {
    input_tokens: 107,
    cache_creation_input_tokens: 20,
    cache_read_input_tokens: 300,
    output_tokens: 43,
    total_tokens: 470,
    record_count: 2,
  });
});

test("Codex token_count events sum last_token_usage increments and keep latest quota windows", async () => {
  const file = await writeJsonl("codex.jsonl", [
    {
      timestamp: "2026-06-19T03:00:00.000Z",
      type: "event_msg",
      payload: {
        type: "token_count",
        info: {
          last_token_usage: {
            input_tokens: 10,
            cached_input_tokens: 5,
            output_tokens: 2,
            total_tokens: 17,
          },
          total_token_usage: {
            input_tokens: 99999,
            cached_input_tokens: 99999,
            output_tokens: 99999,
            total_tokens: 99999,
          },
        },
        rate_limits: {
          primary: {
            used_percent: 2,
            window_minutes: 300,
            resets_at: 1780000000,
          },
        },
      },
    },
    {
      timestamp: "2026-06-19T04:00:00.000Z",
      type: "event_msg",
      payload: {
        type: "token_count",
        info: {
          last_token_usage: {
            input_tokens: 8,
            cached_input_tokens: 0,
            output_tokens: 4,
            total_tokens: 12,
          },
        },
        rate_limits: {
          primary: {
            used_percent: 3,
            window_minutes: 300,
            resets_at: 1780003600,
          },
          secondary: {
            used_percent: 9,
            window_minutes: 10080,
            resets_at: 1780500000,
          },
        },
      },
    },
  ]);

  const result = await parseCodexJsonlFiles([file]);

  assert.equal(result.event_count, 2);
  assert.equal(result.total_tokens, 29);
  assert.deepEqual(result.daily_usage["2026-06-19"], {
    input_tokens: 18,
    cached_input_tokens: 5,
    output_tokens: 6,
    total_tokens: 29,
    event_count: 2,
  });
  assert.deepEqual(result.hourly_usage["11"], {
    input_tokens: 10,
    cached_input_tokens: 5,
    output_tokens: 2,
    total_tokens: 17,
    event_count: 1,
  });
  assert.deepEqual(result.hourly_usage["12"], {
    input_tokens: 8,
    cached_input_tokens: 0,
    output_tokens: 4,
    total_tokens: 12,
    event_count: 1,
  });
  assert.deepEqual(result.quota.primary, {
    used_percent: 3,
    remaining_percent: 97,
    window_minutes: 300,
    resets_at: "2026-05-28T21:26:40.000Z",
  });
  assert.equal(result.quota.secondary.used_percent, 9);
});

test("Claude /usage JSON result is parsed into quota percentages", () => {
  const result = parseClaudeUsageJson(
    JSON.stringify({
      result:
        "Current session: 1% used · resets Jun 19 at 5:10pm (Asia/Shanghai)\n" +
        "Current week (all models): 2% used · resets Jun 22 at 6pm (Asia/Shanghai)\n" +
        "Current week (Sonnet only): 0% used\n",
    }),
  );

  assert.deepEqual(result.session, {
    label: "Current session",
    used_percent: 1,
    remaining_percent: 99,
    resets_text: "Jun 19 at 5:10pm (Asia/Shanghai)",
  });
  assert.deepEqual(result.week_all_models, {
    label: "Current week (all models)",
    used_percent: 2,
    remaining_percent: 98,
    resets_text: "Jun 22 at 6pm (Asia/Shanghai)",
  });
  assert.deepEqual(result.week_sonnet_only, {
    label: "Current week (Sonnet only)",
    used_percent: 0,
    remaining_percent: 100,
    resets_text: null,
  });
});

test("Snapshot combines GPT Codex and Claude Code accounts in UI-ready shape", async () => {
  const claudeFile = await writeJsonl("claude.jsonl", [
    {
      type: "assistant",
      timestamp: "2026-06-19T01:00:00.000Z",
      message: {
        id: "msg_1",
        model: "claude-sonnet-4-20250514",
        usage: {
          input_tokens: 5,
          cache_creation_input_tokens: 0,
          cache_read_input_tokens: 15,
          output_tokens: 10,
        },
      },
    },
  ]);
  const codexFile = await writeJsonl("codex.jsonl", [
    {
      timestamp: "2026-06-19T02:00:00.000Z",
      type: "event_msg",
      payload: {
        type: "token_count",
        info: {
          last_token_usage: {
            input_tokens: 1,
            cached_input_tokens: 2,
            output_tokens: 3,
            total_tokens: 6,
          },
        },
      },
    },
  ]);

  const snapshot = await buildUsageSnapshot({
    claudeFiles: [claudeFile],
    codexFiles: [codexFile],
    claudeQuotaJson: JSON.stringify({ result: "Current session: 4% used\n" }),
    now: new Date("2026-06-19T08:00:00.000Z"),
  });

  assert.equal(snapshot.generated_at, "2026-06-19T08:00:00.000Z");
  assert.equal(snapshot.version, 1);
  assert.equal(snapshot.accounts.gpt_codex.total_tokens, 6);
  assert.equal(snapshot.accounts.claude_code.total_tokens, 30);
  assert.equal(snapshot.accounts.gpt_codex.hourly_usage["10"].total_tokens, 6);
  assert.equal(snapshot.accounts.claude_code.hourly_usage["09"].total_tokens, 30);
  assert.equal(snapshot.accounts.claude_code.quota.session.used_percent, 4);
  assert.deepEqual(snapshot.today, {
    date: "2026-06-19",
    total_tokens: 36,
    gpt_codex_tokens: 6,
    claude_code_tokens: 30,
  });
});

test("Codex quota uses the latest usable window even when current event reports zero-only limits", async () => {
  const file = await writeJsonl("codex-quota.jsonl", [
    {
      timestamp: "2026-06-19T09:00:00.000Z",
      type: "event_msg",
      payload: {
        type: "token_count",
        info: { last_token_usage: { total_tokens: 10 } },
        rate_limits: {
          primary: { used_percent: 4, window_minutes: 300, resets_at: 1780000000 },
          secondary: { used_percent: 11, window_minutes: 10080, resets_at: 1780500000 },
        },
      },
    },
    {
      timestamp: "2026-06-19T10:00:00.000Z",
      type: "event_msg",
      payload: {
        type: "token_count",
        info: { last_token_usage: { total_tokens: 20 } },
        rate_limits: {
          primary: { used_percent: 0, window_minutes: 300, resets_at: 1780003600 },
          secondary: { used_percent: 0, window_minutes: 10080, resets_at: 1780503600 },
          credits: { window_minutes: null, resets_at: null },
        },
      },
    },
  ]);

  const result = await parseCodexJsonlFiles([file]);

  assert.equal(result.quota.primary.used_percent, 0);
  assert.equal(result.quota.secondary.used_percent, 0);
  assert.equal(result.quota.credits, undefined);
});

test("Codex websocket rate limit log is parsed as the preferred quota source", () => {
  const quota = parseCodexRateLimitLogBody(
    'stream_request: websocket event: {"type":"codex.rate_limits","plan_type":"pro","rate_limits":{"allowed":true,"limit_reached":false,"primary":{"used_percent":5,"window_minutes":300,"reset_after_seconds":15311,"reset_at":1781876761},"secondary":{"used_percent":11,"window_minutes":10080,"reset_after_seconds":474474,"reset_at":1782335924}},"additional_rate_limits":{"GPT-5.3-Codex-Spark":{"allowed":true}}}',
  );

  assert.equal(quota.primary.used_percent, 5);
  assert.equal(quota.primary.remaining_percent, 95);
  assert.equal(quota.primary.window_minutes, 300);
  assert.equal(quota.primary.resets_at, "2026-06-19T13:46:01.000Z");
  assert.equal(quota.secondary.used_percent, 11);
  assert.equal(quota.secondary.remaining_percent, 89);
});

test("Snapshot uses Shanghai calendar day for today totals", async () => {
  const codexFile = await writeJsonl("codex-shanghai-day.jsonl", [
    {
      timestamp: "2026-06-18T16:05:00.000Z",
      type: "event_msg",
      payload: {
        type: "token_count",
        info: { last_token_usage: { total_tokens: 88 } },
      },
    },
  ]);

  const snapshot = await buildUsageSnapshot({
    claudeFiles: [],
    codexFiles: [codexFile],
    now: new Date("2026-06-18T16:30:00.000Z"),
  });

  assert.equal(snapshot.today.date, "2026-06-19");
  assert.equal(snapshot.today.gpt_codex_tokens, 88);
  assert.equal(snapshot.accounts.gpt_codex.daily_usage["2026-06-19"].total_tokens, 88);
});

test("Snapshot hourly usage only includes the current Shanghai day", async () => {
  const claudeFile = await writeJsonl("claude-today-hourly.jsonl", [
    {
      type: "assistant",
      timestamp: "2026-06-19T08:20:00.000Z",
      message: {
        id: "claude_yesterday_afternoon",
        usage: {
          input_tokens: 10,
          cache_creation_input_tokens: 0,
          cache_read_input_tokens: 0,
          output_tokens: 5,
        },
      },
    },
    {
      type: "assistant",
      timestamp: "2026-06-19T16:10:00.000Z",
      message: {
        id: "claude_today_midnight",
        usage: {
          input_tokens: 2,
          cache_creation_input_tokens: 0,
          cache_read_input_tokens: 0,
          output_tokens: 3,
        },
      },
    },
  ]);
  const codexFile = await writeJsonl("codex-today-hourly.jsonl", [
    {
      timestamp: "2026-06-19T07:45:00.000Z",
      type: "event_msg",
      payload: {
        type: "token_count",
        info: { last_token_usage: { total_tokens: 20 } },
      },
    },
    {
      timestamp: "2026-06-19T16:05:00.000Z",
      type: "event_msg",
      payload: {
        type: "token_count",
        info: { last_token_usage: { total_tokens: 7 } },
      },
    },
  ]);

  const snapshot = await buildUsageSnapshot({
    claudeFiles: [claudeFile],
    codexFiles: [codexFile],
    now: new Date("2026-06-19T16:30:00.000Z"),
  });

  assert.equal(snapshot.today.date, "2026-06-20");
  assert.equal(snapshot.today.gpt_codex_tokens, 7);
  assert.equal(snapshot.today.claude_code_tokens, 5);
  assert.equal(snapshot.accounts.gpt_codex.hourly_usage["15"], undefined);
  assert.equal(snapshot.accounts.gpt_codex.hourly_usage["00"].total_tokens, 7);
  assert.equal(snapshot.accounts.claude_code.hourly_usage["16"], undefined);
  assert.equal(snapshot.accounts.claude_code.hourly_usage["00"].total_tokens, 5);
});

test("Collector CLI args allow custom roots and optional Claude quota lookup", () => {
  const args = parseCollectorArgs([
    "--claude-root",
    "/tmp/claude",
    "--codex-root",
    "/tmp/codex",
    "--codex-logs-db",
    "/tmp/codex/logs.sqlite",
    "--no-claude-quota",
    "--pretty",
  ]);

  assert.equal(args.claudeRoot, "/tmp/claude");
  assert.equal(args.codexRoot, "/tmp/codex");
  assert.equal(args.codexLogsPath, "/tmp/codex/logs.sqlite");
  assert.equal(args.includeClaudeQuota, false);
  assert.equal(args.pretty, true);
});
