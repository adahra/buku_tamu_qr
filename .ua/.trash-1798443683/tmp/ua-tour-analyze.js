#!/usr/bin/env node
/**
 * Tour-builder Phase 1: graph topology analysis.
 * Reads ua-tour-input.json (nodes, edges, layers), writes ua-tour-results.json.
 */
const fs = require('fs');
const [, , inputPath, outputPath] = process.argv;

if (!inputPath || !outputPath) {
  console.error('Usage: node ua-tour-analyze.js <input.json> <output.json>');
  process.exit(1);
}

let input;
try {
  input = JSON.parse(fs.readFileSync(inputPath, 'utf-8'));
} catch (err) {
  console.error('Failed to read input:', err.message);
  process.exit(1);
}

const { nodes = [], edges = [], layers = [] } = input;
const nodeMap = new Map(nodes.map(n => [n.id, n]));

// adjacency
const inEdges = new Map();  // id -> Set of source ids (fan-in)
const outEdges = new Map(); // id -> Set of target ids (fan-out)
for (const n of nodes) { inEdges.set(n.id, new Set()); outEdges.set(n.id, new Set()); }
for (const e of edges) {
  if (!nodeMap.has(e.source) || !nodeMap.has(e.target)) continue;
  if (e.source === e.target) continue;
  inEdges.get(e.target).add(e.source);
  outEdges.get(e.source).add(e.target);
}

const fanIn = [...nodes].map(n => ({ id: n.id, name: n.name, fanIn: inEdges.get(n.id).size }))
  .sort((a, b) => b.fanIn - a.fanIn || a.id.localeCompare(b.id));
const fanOut = [...nodes].map(n => ({ id: n.id, name: n.name, fanOut: outEdges.get(n.id).size }))
  .sort((a, b) => b.fanOut - a.fanOut || a.id.localeCompare(b.id));

// ---- Entry point candidates ----
const codeEntryNames = new Set([
  'index.ts','index.js','main.ts','main.js','app.ts','app.js','server.ts','server.js',
  'mod.rs','main.go','main.py','main.rs','manage.py','app.py','wsgi.py','asgi.py','run.py',
  '__main__.py','Application.java','Main.java','Program.cs','config.ru','index.php',
  'App.swift','Application.kt','main.cpp','main.c','main.dart','app.dart',
]);
function baseName(filePath) {
  return filePath.split('/').pop();
}
function depthOf(filePath) {
  const p = filePath.replace(/^\.\//, '');
  return p.split('/').length - 1;
}
const allFileNodes = nodes.filter(n => n.type === 'file' || n.type === 'config' || n.type === 'document');
const fanInVals = fanIn.map(x => x.fanIn).sort((a, b) => a - b);
const p25 = fanInVals[Math.floor(fanInVals.length * 0.25)] || 0;
const fanOutVals = fanOut.map(x => x.fanOut).sort((a, b) => a - b);
const p90 = fanOutVals[Math.ceil(fanOutVals.length * 0.9) - 1] || 0;

function scoreEntry(n) {
  let score = 0;
  const bn = baseName(n.filePath);
  const dep = depthOf(n.filePath);
  if (n.type === 'document' && bn === 'README.md' && dep === 0) score += 5;
  else if (n.type === 'document' && bn.endsWith('.md') && dep === 0) score += 2;
  if (codeEntryNames.has(bn)) score += 3;
  if (dep <= 1) score += 1;
  const nFanOut = (outEdges.get(n.id) || new Set()).size;
  if (nFanOut >= p90 && p90 > 0) score += 1;
  const nFanIn = (inEdges.get(n.id) || new Set()).size;
  if (nFanIn <= p25) score += 1;
  return score;
}
const entryPointCandidates = allFileNodes
  .map(n => ({ id: n.id, name: n.name, score: scoreEntry(n), summary: n.summary }))
  .filter(x => x.score > 0)
  .sort((a, b) => b.score - a.score || a.id.localeCompare(b.id))
  .slice(0, 5);

// ---- BFS from top code entry point (skip documents) ----
// Best code entry point (file/config, not a document), independent of overall top-5 cutoff.
const allCode = allFileNodes.filter(n => n.type !== 'document');
const codeEntryCand = [...allCode]
  .map(n => ({ id: n.id, name: n.name, score: scoreEntry(n), summary: n.summary }))
  .sort((a, b) => b.score - a.score || a.id.localeCompare(b.id))[0];
const codeEntry = codeEntryCand && codeEntryCand.score > 0 ? codeEntryCand : null;
let bfs = { startNode: null, order: [], depthMap: {}, byDepth: {} };
if (codeEntry) {
  const start = codeEntry.id;
  const visited = new Set([start]);
  const queue = [start];
  const depthMap = { [start]: 0 };
  const order = [start];
  const byDepth = { '0': [start] };
  while (queue.length) {
    const cur = queue.shift();
    const d = depthMap[cur];
    const targets = [...(outEdges.get(cur) || new Set())]
      .filter(t => nodeMap.get(t).type !== 'document')
      .filter(t => !visited.has(t));
    for (const t of targets) {
      visited.add(t);
      depthMap[t] = d + 1;
      order.push(t);
      (byDepth[String(d + 1)] = byDepth[String(d + 1)] || []).push(t);
      queue.push(t);
    }
  }
  bfs = { startNode: start, order, depthMap, byDepth };
}

// ---- Non-code file inventory ----
const nonCodeFiles = {
  documentation: [],
  infrastructure: [],
  data: [],
  config: [],
};
for (const n of nodes) {
  if (n.type === 'document') nonCodeFiles.documentation.push({ id: n.id, name: n.name, summary: n.summary });
  else if (n.type === 'service' || n.type === 'pipeline' || n.type === 'resource') nonCodeFiles.infrastructure.push({ id: n.id, name: n.name, summary: n.summary });
  else if (n.type === 'table' || n.type === 'schema' || n.type === 'endpoint') nonCodeFiles.data.push({ id: n.id, name: n.name, summary: n.summary });
  else if (n.type === 'config') nonCodeFiles.config.push({ id: n.id, name: n.name, summary: n.summary });
}

// ---- Clusters: bidirectional pairs expanded ----
const outSet = new Map();
for (const e of edges) {
  if (!nodeMap.has(e.source) || !nodeMap.has(e.target)) continue;
  if (!outSet.has(e.source)) outSet.set(e.source, new Set());
  outSet.get(e.source).add(e.target);
}
const biPairs = new Set();
for (const e of edges) {
  if (!nodeMap.has(e.source) || !nodeMap.has(e.target)) continue;
  const rev = outSet.get(e.target);
  if (rev && rev.has(e.source)) {
    const pair = [e.source, e.target].sort().join('\0');
    biPairs.add(pair);
  }
}
let clusters = [];
for (const pair of biPairs) {
  const [a, b] = pair.split('\0');
  let cluster = new Set([a, b]);
  let changed = true;
  while (changed) {
    changed = false;
    for (const n of nodes) {
      if (cluster.has(n.id)) continue;
      const outs = outSet.get(n.id) || new Set();
      const ins = inEdges.get(n.id) || new Set();
      let conns = 0;
      for (const m of cluster) {
        if (outs.has(m) || ins.has(m)) conns++;
      }
      if (conns >= 2 && cluster.size < 6) { cluster.add(n.id); changed = true; }
    }
  }
  let edgeCount = 0;
  for (const e of edges) {
    if (cluster.has(e.source) && cluster.has(e.target)) edgeCount++;
  }
  clusters.push({ nodes: [...cluster], edgeCount });
}
clusters.sort((a, b) => b.edgeCount - a.edgeCount || a.nodes.length - b.nodes.length);
clusters = clusters.slice(0, 10);

// ---- Node summary index ----
const nodeSummaryIndex = {};
for (const n of nodes) {
  nodeSummaryIndex[n.id] = { name: n.name, type: n.type, summary: n.summary };
}

const results = {
  scriptCompleted: true,
  entryPointCandidates,
  fanInRanking: fanIn.slice(0, 20),
  fanOutRanking: fanOut.slice(0, 20),
  bfsTraversal: bfs,
  nonCodeFiles,
  clusters,
  layers: { count: layers.length, list: layers },
  nodeSummaryIndex,
  totalNodes: nodes.length,
  totalEdges: edges.length,
};
fs.writeFileSync(outputPath, JSON.stringify(results, null, 2));
console.log('Topology analysis complete:', outputPath);
console.log('entryPoints:', JSON.stringify(entryPointCandidates.map(e => ({ id: e.id, score: e.score }))));
console.log('bfs start:', bfs.startNode, 'order len:', bfs.order.length);
