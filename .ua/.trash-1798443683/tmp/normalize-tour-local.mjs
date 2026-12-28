// Local patched copy of normalize-tour.mjs: inlines resolveUaDir since
// @understand-anything/core is not built in this environment.
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { existsSync, readFileSync, realpathSync, renameSync, writeFileSync } from 'node:fs';
import { buildPathIndex, normalizeAssembled, normalizeTour } from '/home/tovi/.agents/skills/understand/finalize-incremental.mjs';

const __dirname = dirname(fileURLToPath(import.meta.url));

function resolveUaDir(projectRoot) {
  return resolve(projectRoot, '.ua');
}

function readJson(path) {
  return JSON.parse(readFileSync(path, 'utf-8'));
}

function atomicWriteJson(path, value) {
  const tempPath = `${path}.tmp-${process.pid}-${Date.now()}`;
  writeFileSync(tempPath, `${JSON.stringify(value, null, 2)}\n`, 'utf-8');
  renameSync(tempPath, path);
  JSON.parse(readFileSync(path, 'utf-8'));
}

const args = process.argv.slice(2);
if (args.length !== 1 || args[0].startsWith('--')) {
  console.error('Usage: node normalize-tour-local.mjs <projectRoot>');
  process.exit(1);
}

const projectRoot = realpathSync(args[0]);
const uaDir = resolveUaDir(projectRoot);
const intermediateDir = join(uaDir, 'intermediate');
const graphPath = join(intermediateDir, 'assembled-graph.json');
const tourPath = join(intermediateDir, 'tour.json');

if (!existsSync(graphPath)) {
  console.error('normalize-tour-local.mjs failed: intermediate/assembled-graph.json is missing; run the merge phase first');
  process.exit(1);
}
if (!existsSync(tourPath)) {
  console.error('normalize-tour-local.mjs failed: intermediate/tour.json is missing; run tour-builder first');
  process.exit(1);
}

const assembled = normalizeAssembled(readJson(graphPath));
if (assembled.nodes.length === 0) {
  console.error('normalize-tour-local.mjs failed: assembled-graph.json has no usable nodes');
  process.exit(1);
}
const nodeIds = new Set(assembled.nodes.map(node => node.id));
const normalized = normalizeTour(readJson(tourPath), nodeIds, buildPathIndex(assembled.nodes));

atomicWriteJson(join(intermediateDir, 'tour.normalized.json'), normalized);
process.stdout.write(`Tour normalized: ${normalized.length} step(s) -> tour.normalized.json\n`);
