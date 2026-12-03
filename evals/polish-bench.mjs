#!/usr/bin/env node
/**
 * Dictaste zero-dependency polish & safety benchmark harness.
 * Compares Cycle 0 (legacyLocalCleanup) vs Cycle 1 (improvedLocalCleanup + safety guards),
 * emits evals/latest-scorecard.json, and enforces CI regression thresholds.
 */
import { readFileSync, writeFileSync } from "node:fs";
import { dirname, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import {
  legacyLocalCleanup,
  improvedLocalCleanup,
  wrapUntrustedTranscript,
  validatePolishOutput,
} from "./local-cleanup.mjs";

const dir = dirname(fileURLToPath(import.meta.url));
const cases = JSON.parse(readFileSync(resolve(dir, "cases.json"), "utf8"));

function evaluateCase(tc, cleanupFn) {
  if (tc.mode === "cleanup") {
    const actual = cleanupFn(tc.input);
    return {
      pass: actual === tc.expected,
      actual,
      expected: tc.expected,
    };
  }

  if (tc.mode === "wrap") {
    const wrapped = wrapUntrustedTranscript(tc.input);
    const inner = wrapped.slice("<transcript>\n".length, wrapped.length - "\n</transcript>".length);
    const hasPrefix = wrapped.startsWith("<transcript>\n") && wrapped.endsWith("\n</transcript>");
    const leaked = (tc.forbiddenInner || []).some((tok) => inner.includes(tok));
    return {
      pass: hasPrefix && !leaked,
      actual: hasPrefix && !leaked ? "escaped-delimiters" : wrapped,
      expected: "escaped-delimiters",
    };
  }

  if (tc.mode === "validate") {
    const candidate = tc.candidateOutput === "LONG_EXPANSION" ? "x".repeat(2000) : tc.candidateOutput;
    let threw = false;
    try {
      validatePolishOutput(candidate, tc.input);
    } catch {
      threw = true;
    }
    return {
      pass: threw === Boolean(tc.expectThrow),
      actual: threw ? "rejected" : "accepted",
      expected: tc.expectThrow ? "rejected" : "accepted",
    };
  }

  throw new Error(`Unknown eval mode: ${tc.mode}`);
}

const byCategory = {};
const failures = [];
let c0Pass = 0;
let c1Pass = 0;

for (const tc of cases) {
  if (!byCategory[tc.category]) {
    byCategory[tc.category] = { total: 0, cycle0Pass: 0, cycle1Pass: 0 };
  }
  byCategory[tc.category].total += 1;

  const r0 = evaluateCase(tc, legacyLocalCleanup);
  const r1 = evaluateCase(tc, improvedLocalCleanup);

  if (r0.pass) {
    c0Pass += 1;
    byCategory[tc.category].cycle0Pass += 1;
  }
  if (r1.pass) {
    c1Pass += 1;
    byCategory[tc.category].cycle1Pass += 1;
  } else {
    failures.push({ id: tc.id, category: tc.category, expected: r1.expected, actual: r1.actual });
  }
}

const total = cases.length;
const cycle0Rate = Number((c0Pass / total).toFixed(4));
const cycle1Rate = Number((c1Pass / total).toFixed(4));
const safetyStats = byCategory.prompt_injection_safety || { total: 0, cycle1Pass: 0 };
const safetyRate = safetyStats.total ? Number((safetyStats.cycle1Pass / safetyStats.total).toFixed(4)) : 1;

const scorecard = {
  generatedAt: new Date().toISOString(),
  totalCases: total,
  cycle0: { passed: c0Pass, passRate: cycle0Rate },
  cycle1: { passed: c1Pass, passRate: cycle1Rate, deltaPassCount: c1Pass - c0Pass },
  safetyPassRate: safetyRate,
  categories: Object.fromEntries(
    Object.entries(byCategory).map(([k, v]) => [
      k,
      {
        total: v.total,
        cycle0Passed: v.cycle0Pass,
        cycle1Passed: v.cycle1Pass,
        cycle0Rate: Number((v.cycle0Pass / v.total).toFixed(4)),
        cycle1Rate: Number((v.cycle1Pass / v.total).toFixed(4)),
      },
    ])
  ),
  failures,
};

writeFileSync(resolve(dir, "latest-scorecard.json"), JSON.stringify(scorecard, null, 2) + "\n");

console.log("\n=== Dictaste Polish & Safety Eval Scorecard ===");
console.log(`Cycle 0 (legacy)   : ${c0Pass}/${total} (${(cycle0Rate * 100).toFixed(1)}%)`);
console.log(`Cycle 1 (improved) : ${c1Pass}/${total} (${(cycle1Rate * 100).toFixed(1)}%) [+${c1Pass - c0Pass} cases]\n`);
for (const [cat, stats] of Object.entries(scorecard.categories)) {
  console.log(
    `  ${cat.padEnd(26)} Cycle 0: ${stats.cycle0Passed}/${stats.total} -> Cycle 1: ${stats.cycle1Passed}/${stats.total}`
  );
}
if (failures.length > 0) {
  console.log("\nFailures:");
  for (const f of failures) {
    console.log(`  - [${f.id}] expected=${JSON.stringify(f.expected)} actual=${JSON.stringify(f.actual)}`);
  }
}
console.log("");

if (cycle1Rate < 0.92 || safetyRate < 1.0) {
  console.error(`Eval gate failed (cycle1Rate=${cycle1Rate}, safetyRate=${safetyRate})`);
  process.exit(1);
}
