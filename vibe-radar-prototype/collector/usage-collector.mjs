import { execFile } from "node:child_process";
import { readFile, readdir } from "node:fs/promises";
import { homedir } from "node:os";
import { basename, join } from "node:path";
import { promisify } from "node:util";

const execFileAsync = promisify(execFile);

const CLAUDE_USAGE_FIELDS = [
  "input_tokens",
  "cache_creation_input_tokens",
  "cache_read_input_tokens",
  "output_tokens",
];

const CODEX_USAGE_FIELDS = ["input_tokens", "cached_input_tokens", "output_tokens"];
const SHANGHAI_TIME_ZONE = "Asia/Shanghai";
const shanghaiDateTimeFormatter = new Intl.DateTimeFormat("en-US", {
  timeZone: SHANGHAI_TIME_ZONE,
  year: "numeric",
  month: "2-digit",
  day: "2-digit",
  hour: "2-digit",
  hourCycle: "h23",
});

function numberOrZero(value) {
  return Number.isFinite(value) ? value : 0;
}

function shanghaiDateTimeParts(timestamp) {
  const date = timestamp instanceof Date ? timestamp : new Date(timestamp);
  if (!Number.isFinite(date.getTime())) {
    return { day: "unknown", hour: "unknown" };
  }

  const parts = Object.fromEntries(
    shanghaiDateTimeFormatter
      .formatToParts(date)
      .filter((part) => part.type !== "literal")
      .map((part) => [part.type, part.value]),
  );

  return {
    day: `${parts.year}-${parts.month}-${parts.day}`,
    hour: parts.hour,
  };
}

function hourFromTimestamp(timestamp) {
  return shanghaiDateTimeParts(timestamp).hour;
}

function dayFromTimestamp(timestamp) {
  return shanghaiDateTimeParts(timestamp).day;
}

function addClaudeDailyUsage(dailyUsage, day, usage) {
  dailyUsage[day] ??= {
    input_tokens: 0,
    cache_creation_input_tokens: 0,
    cache_read_input_tokens: 0,
    output_tokens: 0,
    total_tokens: 0,
    record_count: 0,
  };

  for (const field of CLAUDE_USAGE_FIELDS) {
    dailyUsage[day][field] += numberOrZero(usage[field]);
  }
  dailyUsage[day].total_tokens += claudeTotalTokens(usage);
  dailyUsage[day].record_count += 1;
}

function addClaudeHourlyUsage(hourlyUsage, hour, usage) {
  hourlyUsage[hour] ??= {
    input_tokens: 0,
    cache_creation_input_tokens: 0,
    cache_read_input_tokens: 0,
    output_tokens: 0,
    total_tokens: 0,
    record_count: 0,
  };

  for (const field of CLAUDE_USAGE_FIELDS) {
    hourlyUsage[hour][field] += numberOrZero(usage[field]);
  }
  hourlyUsage[hour].total_tokens += claudeTotalTokens(usage);
  hourlyUsage[hour].record_count += 1;
}

function addCodexDailyUsage(dailyUsage, day, usage) {
  dailyUsage[day] ??= {
    input_tokens: 0,
    cached_input_tokens: 0,
    output_tokens: 0,
    total_tokens: 0,
    event_count: 0,
  };

  for (const field of CODEX_USAGE_FIELDS) {
    dailyUsage[day][field] += numberOrZero(usage[field]);
  }
  dailyUsage[day].total_tokens += codexTotalTokens(usage);
  dailyUsage[day].event_count += 1;
}

function addCodexHourlyUsage(hourlyUsage, hour, usage) {
  hourlyUsage[hour] ??= {
    input_tokens: 0,
    cached_input_tokens: 0,
    output_tokens: 0,
    total_tokens: 0,
    event_count: 0,
  };

  for (const field of CODEX_USAGE_FIELDS) {
    hourlyUsage[hour][field] += numberOrZero(usage[field]);
  }
  hourlyUsage[hour].total_tokens += codexTotalTokens(usage);
  hourlyUsage[hour].event_count += 1;
}

function claudeTotalTokens(usage) {
  return CLAUDE_USAGE_FIELDS.reduce((sum, field) => sum + numberOrZero(usage[field]), 0);
}

function codexTotalTokens(usage) {
  if (Number.isFinite(usage?.total_tokens)) return usage.total_tokens;
  return CODEX_USAGE_FIELDS.reduce((sum, field) => sum + numberOrZero(usage?.[field]), 0);
}

async function readJsonl(filePath) {
  const text = await readFile(filePath, "utf8");
  const rows = [];
  let invalidLineCount = 0;

  text.split(/\r?\n/).forEach((line, lineIndex) => {
    if (!line.trim()) return;
    try {
      rows.push({ value: JSON.parse(line), lineIndex });
    } catch {
      invalidLineCount += 1;
    }
  });

  return { rows, invalidLineCount };
}

export async function parseClaudeJsonlFiles(filePaths = []) {
  const seenMessageIds = new Set();
  const dailyUsage = {};
  const hourlyUsage = {};
  const hourlyUsageByDay = {};
  let recordCount = 0;
  let duplicateCount = 0;
  let invalidLineCount = 0;
  let totalTokens = 0;

  for (const filePath of filePaths) {
    const { rows, invalidLineCount: invalidRows } = await readJsonl(filePath);
    invalidLineCount += invalidRows;

    for (const { value, lineIndex } of rows) {
      const usage = value?.message?.usage;
      if (!usage) continue;

      const messageId = value?.message?.id ?? `${filePath}:${lineIndex}`;
      if (seenMessageIds.has(messageId)) {
        duplicateCount += 1;
        continue;
      }

      seenMessageIds.add(messageId);
      recordCount += 1;
      totalTokens += claudeTotalTokens(usage);
      const { day, hour } = shanghaiDateTimeParts(value?.timestamp);
      addClaudeDailyUsage(dailyUsage, day, usage);
      addClaudeHourlyUsage(hourlyUsage, hour, usage);
      hourlyUsageByDay[day] ??= {};
      addClaudeHourlyUsage(hourlyUsageByDay[day], hour, usage);
    }
  }

  return {
    collector: "claude-project-jsonl-message-usage",
    files_scanned: filePaths.length,
    invalid_line_count: invalidLineCount,
    record_count: recordCount,
    duplicate_count: duplicateCount,
    total_tokens: totalTokens,
    daily_usage: sortObjectByKey(dailyUsage),
    hourly_usage: sortObjectByKey(hourlyUsage),
    hourly_usage_by_day: sortNestedObjectByKey(hourlyUsageByDay),
  };
}

export async function parseCodexJsonlFiles(filePaths = []) {
  const dailyUsage = {};
  const hourlyUsage = {};
  const hourlyUsageByDay = {};
  let eventCount = 0;
  let invalidLineCount = 0;
  let totalTokens = 0;
  let latestUsableRateLimitTimestamp = 0;
  let latestUsableQuota = {};

  for (const filePath of filePaths) {
    const { rows, invalidLineCount: invalidRows } = await readJsonl(filePath);
    invalidLineCount += invalidRows;

    for (const { value } of rows) {
      if (value?.type !== "event_msg" || value?.payload?.type !== "token_count") continue;

      const usage = value?.payload?.info?.last_token_usage;
      if (!usage) continue;

      eventCount += 1;
      totalTokens += codexTotalTokens(usage);
      const { day, hour } = shanghaiDateTimeParts(value?.timestamp);
      addCodexDailyUsage(dailyUsage, day, usage);
      addCodexHourlyUsage(hourlyUsage, hour, usage);
      hourlyUsageByDay[day] ??= {};
      addCodexHourlyUsage(hourlyUsageByDay[day], hour, usage);

      if (value?.payload?.rate_limits) {
        const eventTime = Date.parse(value?.timestamp ?? "") || eventCount;
        const normalizedQuota = normalizeCodexRateLimits(value.payload.rate_limits);
        if (hasUsableQuota(normalizedQuota) && eventTime >= latestUsableRateLimitTimestamp) {
          latestUsableRateLimitTimestamp = eventTime;
          latestUsableQuota = normalizedQuota;
        }
      }
    }
  }

  return {
    collector: "codex-jsonl-token-count",
    files_scanned: filePaths.length,
    invalid_line_count: invalidLineCount,
    event_count: eventCount,
    total_tokens: totalTokens,
    daily_usage: sortObjectByKey(dailyUsage),
    hourly_usage: sortObjectByKey(hourlyUsage),
    hourly_usage_by_day: sortNestedObjectByKey(hourlyUsageByDay),
    quota: latestUsableQuota,
  };
}

function normalizeCodexRateLimits(rateLimits) {
  return Object.fromEntries(
    Object.entries(rateLimits)
      .filter(([, value]) => {
        const usedPercent = Number(value?.used_percent);
        return value && typeof value === "object" && Number.isFinite(usedPercent);
      })
      .map(([key, value]) => {
        const usedPercent = Number(value.used_percent);
        const resetSeconds = Number(value.resets_at ?? value.reset_at);
        const windowMinutes = Number(
          value.window_minutes ?? (Number.isFinite(value.limit_window_seconds) ? value.limit_window_seconds / 60 : NaN),
        );
        return [
          key,
          {
            used_percent: usedPercent,
            remaining_percent: Math.max(0, 100 - usedPercent),
            window_minutes: Number.isFinite(windowMinutes) ? windowMinutes : null,
            resets_at: Number.isFinite(resetSeconds)
              ? new Date(resetSeconds * 1000).toISOString()
              : null,
          },
        ];
      }),
  );
}

function hasUsableQuota(quota) {
  return Object.keys(quota).length > 0;
}

export function parseCodexRateLimitLogBody(logBody) {
  const eventJson = extractJsonObjectAfter(String(logBody ?? ""), `"type":"codex.rate_limits"`);
  if (!eventJson) return null;

  const event = JSON.parse(eventJson);
  if (event?.type !== "codex.rate_limits") return null;

  const quota = normalizeCodexRateLimits({
    primary: event.rate_limits?.primary,
    secondary: event.rate_limits?.secondary,
  });

  return hasUsableQuota(quota) ? quota : null;
}

function extractJsonObjectAfter(text, marker) {
  const markerIndex = text.indexOf(marker);
  if (markerIndex < 0) return null;

  const startIndex = text.lastIndexOf("{", markerIndex);
  if (startIndex < 0) return null;

  let depth = 0;
  let isInString = false;
  let isEscaped = false;

  for (let index = startIndex; index < text.length; index += 1) {
    const character = text[index];

    if (isInString) {
      if (isEscaped) {
        isEscaped = false;
      } else if (character === "\\") {
        isEscaped = true;
      } else if (character === "\"") {
        isInString = false;
      }
      continue;
    }

    if (character === "\"") {
      isInString = true;
    } else if (character === "{") {
      depth += 1;
    } else if (character === "}") {
      depth -= 1;
      if (depth === 0) {
        return text.slice(startIndex, index + 1);
      }
    }
  }

  return null;
}

export async function readLatestCodexRateLimitsFromLogs(logsPath = defaultCollectorPaths().codexLogsPath) {
  const query = `
    select feedback_log_body
    from logs
    where target = 'codex_api::endpoint::responses_websocket'
      and feedback_log_body like '%websocket event: {"type":"codex.rate_limits"%'
    order by ts desc, ts_nanos desc, id desc
    limit 10
  `;
  const { stdout } = await execFileAsync("sqlite3", ["-json", logsPath, query], {
    timeout: 5_000,
    maxBuffer: 1024 * 1024,
  });
  const rows = JSON.parse(stdout || "[]");

  for (const row of rows) {
    const quota = parseCodexRateLimitLogBody(row.feedback_log_body);
    if (quota) return quota;
  }

  return null;
}

export function parseClaudeUsageJson(rawJson) {
  const parsed = typeof rawJson === "string" ? JSON.parse(rawJson) : rawJson;
  const text = stripAnsi(String(parsed?.result ?? parsed?.message ?? parsed ?? ""));
  const quota = {};

  for (const line of text.split(/\r?\n/)) {
    const match = line
      .trim()
      .match(/^(.+?):\s*(\d+(?:\.\d+)?)%\s+used(?:\s*[·•-]\s*resets\s+(.+))?$/);
    if (!match) continue;

    const [, label, usedText, resetsText] = match;
    const usedPercent = Number(usedText);
    quota[quotaKeyForClaudeLabel(label)] = {
      label,
      used_percent: usedPercent,
      remaining_percent: Math.max(0, 100 - usedPercent),
      resets_text: resetsText ?? null,
    };
  }

  return quota;
}

function quotaKeyForClaudeLabel(label) {
  const normalized = label.toLowerCase();
  if (normalized.includes("session")) return "session";
  if (normalized.includes("sonnet")) return "week_sonnet_only";
  if (normalized.includes("week")) return "week_all_models";
  return normalized.replace(/[^a-z0-9]+/g, "_").replace(/^_|_$/g, "");
}

function stripAnsi(text) {
  return text.replace(/\u001b\[[0-9;]*m/g, "");
}

export async function buildUsageSnapshot({
  claudeFiles = [],
  codexFiles = [],
  claudeQuotaJson = null,
  codexQuotaOverride = null,
  now = new Date(),
} = {}) {
  const [claudeUsage, codexUsage] = await Promise.all([
    parseClaudeJsonlFiles(claudeFiles),
    parseCodexJsonlFiles(codexFiles),
  ]);
  const generatedAt = now.toISOString();
  const today = dayFromTimestamp(now);
  const gptCodexToday = codexUsage.daily_usage[today]?.total_tokens ?? 0;
  const claudeCodeToday = claudeUsage.daily_usage[today]?.total_tokens ?? 0;
  const gptCodexHourlyToday = hourlyUsageForDay(codexUsage, today);
  const claudeCodeHourlyToday = hourlyUsageForDay(claudeUsage, today);

  return {
    version: 1,
    generated_at: generatedAt,
    today: {
      date: today,
      total_tokens: gptCodexToday + claudeCodeToday,
      gpt_codex_tokens: gptCodexToday,
      claude_code_tokens: claudeCodeToday,
    },
    accounts: {
      gpt_codex: {
        label: "GPT Codex",
        total_tokens: codexUsage.total_tokens,
        daily_usage: codexUsage.daily_usage,
        hourly_usage: gptCodexHourlyToday,
        quota: codexQuotaOverride ?? codexUsage.quota,
        event_count: codexUsage.event_count,
        collector: codexUsage.collector,
      },
      claude_code: {
        label: "Claude Code",
        total_tokens: claudeUsage.total_tokens,
        daily_usage: claudeUsage.daily_usage,
        hourly_usage: claudeCodeHourlyToday,
        quota: claudeQuotaJson ? parseClaudeUsageJson(claudeQuotaJson) : null,
        record_count: claudeUsage.record_count,
        duplicate_count: claudeUsage.duplicate_count,
        collector: claudeUsage.collector,
      },
    },
  };
}

export async function collectUsageSnapshot(options = {}) {
  const args = {
    ...defaultCollectorPaths(),
    includeClaudeQuota: true,
    ...options,
  };

  const [claudeFiles, codexFiles] = await Promise.all([
    findJsonlFiles(args.claudeRoot),
    findJsonlFiles(args.codexRoot),
  ]);
  const diagnostics = {
    claude_quota: { status: args.includeClaudeQuota ? "pending" : "skipped" },
    codex_quota: { status: "pending" },
  };
  let claudeQuotaJson = null;
  let codexQuotaOverride = null;

  if (args.includeClaudeQuota) {
    try {
      claudeQuotaJson = await runClaudeUsageCommand();
      diagnostics.claude_quota = { status: "ok" };
    } catch (error) {
      diagnostics.claude_quota = {
        status: "error",
        message: error instanceof Error ? error.message : String(error),
      };
    }
  }

  try {
    codexQuotaOverride = await readLatestCodexRateLimitsFromLogs(args.codexLogsPath);
    diagnostics.codex_quota = {
      status: codexQuotaOverride ? "ok" : "empty",
      source: args.codexLogsPath,
    };
  } catch (error) {
    diagnostics.codex_quota = {
      status: "fallback_jsonl",
      source: args.codexLogsPath,
      message: error instanceof Error ? error.message : String(error),
    };
  }

  const snapshot = await buildUsageSnapshot({
    claudeFiles,
    codexFiles,
    claudeQuotaJson,
    codexQuotaOverride,
    now: args.now ?? new Date(),
  });

  return {
    ...snapshot,
    sources: {
      claude_code: {
        root: args.claudeRoot,
        files_scanned: claudeFiles.length,
      },
      gpt_codex: {
        root: args.codexRoot,
        files_scanned: codexFiles.length,
      },
    },
    diagnostics,
  };
}

export async function findJsonlFiles(rootDir) {
  const files = [];

  async function walk(dir) {
    let entries;
    try {
      entries = await readdir(dir, { withFileTypes: true });
    } catch {
      return;
    }

    for (const entry of entries) {
      const fullPath = join(dir, entry.name);
      if (entry.isDirectory()) {
        await walk(fullPath);
      } else if (entry.isFile() && entry.name.endsWith(".jsonl")) {
        files.push(fullPath);
      }
    }
  }

  await walk(rootDir);
  return files.sort();
}

export function defaultCollectorPaths() {
  const home = homedir();
  return {
    claudeRoot: join(home, ".claude", "projects"),
    codexRoot: join(home, ".codex", "sessions"),
    codexLogsPath: join(home, ".codex", "logs_2.sqlite"),
  };
}

export function summarizeFiles(filePaths) {
  return filePaths.map((filePath) => basename(filePath));
}

export function parseCollectorArgs(argv = []) {
  const defaults = defaultCollectorPaths();
  const args = {
    claudeRoot: defaults.claudeRoot,
    codexRoot: defaults.codexRoot,
    codexLogsPath: defaults.codexLogsPath,
    includeClaudeQuota: true,
    pretty: false,
    help: false,
  };

  for (let index = 0; index < argv.length; index += 1) {
    const arg = argv[index];
    if (arg === "--claude-root") {
      args.claudeRoot = readOptionValue(argv, (index += 1), arg);
    } else if (arg === "--codex-root") {
      args.codexRoot = readOptionValue(argv, (index += 1), arg);
    } else if (arg === "--codex-logs-db") {
      args.codexLogsPath = readOptionValue(argv, (index += 1), arg);
    } else if (arg === "--no-claude-quota") {
      args.includeClaudeQuota = false;
    } else if (arg === "--pretty") {
      args.pretty = true;
    } else if (arg === "--help" || arg === "-h") {
      args.help = true;
    } else {
      throw new Error(`Unknown option: ${arg}`);
    }
  }

  return args;
}

function readOptionValue(argv, index, optionName) {
  const value = argv[index];
  if (!value || value.startsWith("--")) {
    throw new Error(`${optionName} requires a value`);
  }
  return value;
}

export async function runClaudeUsageCommand() {
  const { stdout } = await execFileAsync(
    "claude",
    ["--print", "/usage", "--output-format", "json", "--permission-mode", "dontAsk", "--tools", ""],
    { timeout: 20_000, maxBuffer: 1024 * 1024 },
  );
  return stdout;
}

function sortObjectByKey(object) {
  return Object.fromEntries(Object.entries(object).sort(([left], [right]) => left.localeCompare(right)));
}

function sortNestedObjectByKey(object) {
  return Object.fromEntries(
    Object.entries(object)
      .sort(([left], [right]) => left.localeCompare(right))
      .map(([key, value]) => [key, sortObjectByKey(value)]),
  );
}

function hourlyUsageForDay(usage, day) {
  return sortObjectByKey(usage.hourly_usage_by_day?.[day] ?? {});
}
