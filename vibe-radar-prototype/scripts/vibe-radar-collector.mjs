#!/usr/bin/env node

import { collectUsageSnapshot, parseCollectorArgs } from "../collector/usage-collector.mjs";

function helpText() {
  return `vibe radar collector

Usage:
  npm run collector -- [options]

Options:
  --pretty             Print formatted JSON.
  --no-claude-quota    Skip "claude --print /usage" quota lookup.
  --claude-root PATH   Override Claude Code JSONL root.
  --codex-root PATH    Override Codex CLI JSONL root.
  -h, --help           Show this help.
`;
}

try {
  const args = parseCollectorArgs(process.argv.slice(2));
  if (args.help) {
    process.stdout.write(helpText());
  } else {
    const snapshot = await collectUsageSnapshot(args);
    process.stdout.write(JSON.stringify(snapshot, null, args.pretty ? 2 : 0));
    process.stdout.write("\n");
  }
} catch (error) {
  process.stderr.write(`${error instanceof Error ? error.message : String(error)}\n`);
  process.exitCode = 1;
}
