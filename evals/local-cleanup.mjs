/**
 * Dictaste deterministic local transcript cleanup and prompt-injection safety guards.
 * Shared across eval benchmarks and client reference implementations.
 */

export const MAX_POLISH_INPUT_CHARS = 24_000;

export function stripControlChars(value) {
  return String(value || "").replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/g, "");
}

/**
 * Cycle 0 baseline (original localCleanup implementation from universal/src/lib/polish.ts).
 * Retained solely to measure Cycle-over-Cycle improvements in polish-bench.mjs.
 */
export function legacyLocalCleanup(text) {
  let cleaned = stripControlChars(text)
    .replace(/\b(?:um+|uh+|erm+|ah+)\b[,.]?\s*/gi, "")
    .replace(/\b(\w+)(?:\s+\1\b)+/gi, "$1")
    .replace(/\s+([,.;!?])/g, "$1")
    .replace(/([,.;!?]){2,}/g, "$1")
    .replace(/\s{2,}/g, " ")
    .trim();

  if (!cleaned) return "";
  cleaned = cleaned.charAt(0).toUpperCase() + cleaned.slice(1);
  if (!/[.!?]$/.test(cleaned)) cleaned += ".";
  return cleaned;
}

/**
 * Cycle 2 upgraded deterministic local cleanup:
 * - Preserves paragraph breaks (\n\n), URLs (including localhost Ollama/LM Studio), and inline code spans
 * - Handles spoken self-corrections ("scratch that", "no wait", "actually wait", "sorry i meant")
 * - Normalizes spoken CLI double-dash flags ("dash dash dry-run" -> "--dry-run")
 * - Removes English and multilingual hesitation fillers (um, uh, erm, ah, hmm, euh, aehm/ähm, ehm)
 *   without crushing ellipses (...) or leaving orphan commas
 * - Preserves legitimate English doubles ("had had", "that that") while removing stutters
 * - Capitalizes standalone pronoun "i" / contractions ("i'm", "i'll", "i've", "i'd")
 * - Capitalizes every sentence start (without mangling URLs, backtick code, or ellipses)
 */
export function improvedLocalCleanup(text) {
  const source = stripControlChars(text);
  const rawParagraphs = source.replace(/\r\n?/g, "\n").split(/\n\s*\n+/);
  const cleanedParagraphs = [];

  for (const rawParagraph of rawParagraphs) {
    let p = rawParagraph.replace(/[\t\n]+/g, " ").trim();
    if (!p) continue;

    // Protect URLs and inline code spans before normalization.
    const tokens = [];
    const stash = (prefix, value) => {
      const idx = tokens.length;
      tokens.push(value);
      return `\uE000${prefix}_${idx}\uE001`;
    };

    p = p.replace(/`[^`]+`/g, (m) => stash("CODE", m));
    p = p.replace(/https?:\/\/[^\s)]+/gi, (m) => stash("URL", m));

    // Spoken single-token self-corrections.
    p = p.replace(/(^|\s)([A-Za-z0-9$€£%#@_.':/-]+),?\s+\b(?:scratch that|actually wait|sorry i meant)\b,?\s+/gi, "$1");
    p = p.replace(/(^|\s)([A-Za-z0-9$€£%#@_.':/-]+),\s*\bno wait\b,?\s+/gi, "$1");

    // Spoken CLI flags outside protected backtick spans.
    p = p.replace(/(^|\s)\bdash dash ([A-Za-z0-9]+(?:-[A-Za-z0-9]+)*)\b/gi, (_m, lead, flag) => `${lead}--${flag.toLowerCase()}`);

    // Remove English and multilingual hesitation fillers without crushing ellipses or leaving orphan commas.
    p = p.replace(/\u2026/g, "...");
    p = p.replace(/^(?:i mean|well),\s+(?=(?:um+|uh+|erm+|ah+|hmm+|euh+|[äÄ]hm+|ehm+)(?:$|[\s,.]))/i, "");
    p = p.replace(/^(?:\s*(?:um+|uh+|erm+|ah+|hmm+|euh+|[äÄ]hm+|ehm+)(?:\.\.\.|[,.])?)+(?=\s|$)/i, "");
    p = p.replace(/,\s*(?:um+|uh+|erm+|ah+|hmm+|euh+|[äÄ]hm+|ehm+)(?=\s*\.\.\.)/gi, "");
    p = p.replace(/(?:(?<=^)|(?<=[\s,;("']))(?:um+|uh+|erm+|ah+|hmm+|euh+|[äÄ]hm+|ehm+)(?=$|[\s,;:.!?)"'])(?:(?!\.\.)[,.])?\s*/gi, "");
    p = p.replace(/^you know,\s+/i, "");
    p = p.replace(/,\s*you know\s*,/gi, ", ");

    // Collapse accidental stutters while preserving legitimate English doubles.
    p = p.replace(/\b([A-Za-z]+)(?:\s+\1\b)+/gi, (_full, word) =>
      /^(?:had|that)$/i.test(word) ? `${word} ${word}` : word
    );

    // Capitalize standalone pronoun "i" and contractions.
    p = p.replace(/(?<![.\w-])i(?=(?:'(?:m|ll|ve|d)\b|\s|$|[,!?;.]))(?!\.(?:e|g)\b)/g, "I");

    // Clean punctuation spacing while preserving ellipses.
    p = p.replace(/\.\.\./g, "\uE000ELLIPSIS\uE001");
    p = p.replace(/\s+([,.;!?])/g, "$1");
    p = p.replace(/([,.;!?]){2,}/g, "$1");
    p = p.replace(/([,;])\s*([.!?])/g, "$2");
    p = p.replace(/,\s*,+/g, ",");
    p = p.replace(/\uE000ELLIPSIS\uE001/g, "...");

    p = p.replace(/\s{2,}/g, " ");
    p = p.replace(/^[,;:\s]+/, "").replace(/[,;]+\s*$/, "").trim();
    if (!p || !/[A-Za-z0-9]/.test(p)) continue;

    // Capitalize paragraph start and sentence starts (skipping "...").
    p = p.replace(/^([a-z])/, (_, c) => c.toUpperCase());
    p = p.replace(/([.!?]\s+)([a-z])/g, (match, sep, c, offset, str) => {
      if (offset >= 2 && str.slice(offset - 2, offset + 1) === "...") {
        return match;
      }
      return sep + c.toUpperCase();
    });

    const endsWithProtectedUrlOrCode = /\uE000(?:URL|CODE)_\d+\uE001$/.test(p);

    // Restore protected tokens.
    p = p.replace(/\uE000(?:CODE|URL)_(\d+)\uE001/g, (_, idx) => tokens[Number(idx)]);

    if (!endsWithProtectedUrlOrCode && !/[.!?:;)\]"`']$/.test(p)) {
      p += ".";
    }
    cleanedParagraphs.push(p);
  }

  return cleanedParagraphs.join("\n\n");
}

export function wrapUntrustedTranscript(text) {
  const cleaned = stripControlChars(text);
  const escaped = cleaned.replace(/<\s*\/?\s*transcript\b[^>]*>/gi, (match) =>
    match.replace("<", "<\u200B")
  );
  return `<transcript>\n${escaped}\n</transcript>`;
}

export function validatePolishOutput(result, original) {
  const cleaned = typeof result === "string" ? result.trim() : "";
  if (!cleaned) {
    throw new Error("The polish service returned no text.");
  }
  if (cleaned.length > String(original || "").length * 6 + 800) {
    throw new Error("The polish result looked unsafe, so Dictaste kept your original text.");
  }
  return cleaned;
}
