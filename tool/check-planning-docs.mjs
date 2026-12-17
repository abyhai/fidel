import { existsSync, readFileSync, readdirSync, statSync } from 'node:fs';
import { basename, dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const phases = Array.from({ length: 20 }, (_, index) => String(index).padStart(2, '0'));
const statuses = new Set(['Complete', 'Partial', 'Not started', 'Blocked', 'In progress']);
const requiredDocuments = [
  'AGENTS.md',
  'docs/remaining-development-roadmap.md',
  'docs/implementation-status.md',
  'docs/current-implementation-audit.md',
];

// This is a structural check, not an assessment of the claims or linked evidence.
// Code examples and external URLs are ignored; local anchor names are not checked.
function prose(markdown) {
  return markdown.replace(/```[^\n]*\n[\s\S]*?```|~~~[^\n]*\n[\s\S]*?~~~/g, '')
    .replace(/`[^`\n]*`/g, '');
}

function links(markdown) {
  const found = [];
  const text = prose(markdown);
  for (const match of text.matchAll(/\[[^\]\n]*\]\(\s*(<[^>\n]+>|[^)\s]+)(?:\s+[^)]*)?\)/g)) {
    found.push(match[1].replace(/^<|>$/g, ''));
  }
  for (const match of text.matchAll(/^\s*\[[^\]\n]+\]:\s*(<[^>\n]+>|\S+)/gm)) {
    found.push(match[1].replace(/^<|>$/g, ''));
  }
  return found;
}

function localTarget(root, document, href) {
  if (!href || href.startsWith('#') || /^[a-z][a-z\d+.-]*:/i.test(href) || href.startsWith('//')) {
    return null;
  }
  const pathname = decodeURIComponent(href.split(/[?#]/, 1)[0]);
  return pathname.startsWith('/')
    ? resolve(root, pathname.slice(1))
    : resolve(dirname(join(root, document)), pathname);
}

function hasEvidenceLink(row, document) {
  if (links(row).length > 0) return true;
  const normalize = (label) => label.trim().replace(/\s+/g, ' ').toLowerCase();
  const definitions = new Set([...prose(document).matchAll(/^\s*\[([^\]\n]+)\]:/gm)].map((match) => normalize(match[1])));
  for (const match of row.matchAll(/\[([^\]\n]+)\]\[([^\]\n]*)\]/g)) {
    if (definitions.has(normalize(match[2] || match[1]))) return true;
  }
  return false;
}

function checkInventory(entries, label, errors) {
  for (const phase of phases) {
    const count = entries.filter((entry) => entry.phase === phase).length;
    if (count !== 1) errors.push(`${label}: phase ${phase} must appear exactly once (found ${count}).`);
  }
  for (const entry of entries) {
    if (!phases.includes(entry.phase)) errors.push(`${label}: unknown phase ${entry.phase}; expected 00–19.`);
  }
}

export function checkPlanningDocs(rootDirectory) {
  const root = resolve(rootDirectory);
  const errors = [];
  const documents = new Map();
  const promptsDirectory = join(root, 'docs/prompts');
  const promptDocuments = existsSync(promptsDirectory)
    ? readdirSync(promptsDirectory).filter((name) => name.endsWith('.md')).sort().map((name) => `docs/prompts/${name}`)
    : [];
  if (!existsSync(promptsDirectory)) errors.push('Missing planning directory: docs/prompts.');

  for (const document of [...requiredDocuments, ...promptDocuments]) {
    const absolute = join(root, document);
    if (!existsSync(absolute) || !statSync(absolute).isFile()) {
      errors.push(`Missing planning document: ${document}.`);
      continue;
    }
    const markdown = readFileSync(absolute, 'utf8');
    documents.set(document, markdown);
    for (const href of links(markdown)) {
      try {
        const target = localTarget(root, document, href);
        if (target && !existsSync(target)) errors.push(`${document}: missing local link target "${href}".`);
      } catch {
        errors.push(`${document}: invalid local link target "${href}".`);
      }
    }
  }

  const roadmapPath = 'docs/remaining-development-roadmap.md';
  const statusPath = 'docs/implementation-status.md';
  const roadmap = [];
  const statusRows = [];
  if (documents.has(roadmapPath)) {
    for (const match of prose(documents.get(roadmapPath)).matchAll(/^\s*-\s*\[([ xX])\]\s*\[Phase\s+(\d+)\b[^\]\n]*\]\(([^)\n]+)\)/gm)) {
      const entry = { phase: match[2], checked: match[1].toLowerCase() === 'x' };
      roadmap.push(entry);
      const href = match[3].trim().replace(/^<|>$/g, '');
      try {
        const target = localTarget(root, roadmapPath, href);
        if (!target || dirname(target) !== promptsDirectory || !basename(target).startsWith(`${entry.phase}-`) || !target.endsWith('.md') || !existsSync(target) || !statSync(target).isFile()) {
          errors.push(`Roadmap: phase ${entry.phase} must link to an existing docs/prompts/${entry.phase}-*.md prompt.`);
        }
      } catch {
        errors.push(`Roadmap: phase ${entry.phase} has an invalid prompt link.`);
      }
    }
    checkInventory(roadmap, 'Roadmap', errors);
  }

  if (documents.has(statusPath)) {
    for (const line of prose(documents.get(statusPath)).split(/\r?\n/)) {
      const cells = line.trim().split('|').slice(1, -1).map((cell) => cell.trim());
      if (cells.length < 3 || !/^\d+$/.test(cells[0])) continue;
      const entry = { phase: cells[0], status: cells[1] };
      statusRows.push(entry);
      if (!statuses.has(entry.status)) errors.push(`Status: phase ${entry.phase} has invalid status "${entry.status}".`);
      if (entry.status === 'Complete' && !hasEvidenceLink(cells.slice(2).join(' | '), documents.get(statusPath))) {
        errors.push(`Status: complete phase ${entry.phase} needs at least one evidence link.`);
      }
    }
    checkInventory(statusRows, 'Status', errors);
  }

  for (const entry of roadmap) {
    const matching = statusRows.filter((row) => row.phase === entry.phase);
    if (matching.length === 1 && entry.checked !== (matching[0].status === 'Complete')) {
      errors.push(`Phase ${entry.phase}: roadmap checkbox must be checked if and only if status is Complete.`);
    }
  }

  return { errors, documentsChecked: documents.size, phasesChecked: phases.length };
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const result = checkPlanningDocs(process.argv[2] ?? fileURLToPath(new URL('../', import.meta.url)));
  if (result.errors.length > 0) {
    console.error(result.errors.map((error) => `- ${error}`).join('\n'));
    process.exitCode = 1;
  } else {
    console.log(`Planning docs passed: ${result.documentsChecked} documents, phases 00–19, local link targets and status/evidence consistency. Evidence claims and anchor fragments require review.`);
  }
}
