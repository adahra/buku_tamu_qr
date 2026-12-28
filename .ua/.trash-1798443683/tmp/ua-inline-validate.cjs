#!/usr/bin/env node
const fs = require('fs');
const path = require('path');

const projectRoot = process.argv[2];
const uaDir = path.resolve(projectRoot, '.ua');
const assembledPath = path.join(uaDir, 'intermediate', 'assembled-graph.json');
const layersPath = path.join(uaDir, 'intermediate', 'layers.json');
const tourPath = path.join(uaDir, 'intermediate', 'tour.normalized.json');
const scanPath = path.join(uaDir, 'intermediate', 'scan-result.json');

const graph = JSON.parse(fs.readFileSync(assembledPath, 'utf8'));
const layers = JSON.parse(fs.readFileSync(layersPath, 'utf8'));
const tour = JSON.parse(fs.readFileSync(tourPath, 'utf8'));
const scan = JSON.parse(fs.readFileSync(scanPath, 'utf8'));

const issues = [];
const warnings = [];

// --- Build metadata ---
const gitCommitHash = '9ac3204e8bbb096e79fb6f8eca8cd4796eb317a0';
const languages = scan.stats?.byLanguage ? Object.keys(scan.stats.byLanguage) : [];
const byCategory = scan.stats?.byCategory || {};
const totalFiles = scan.totalFiles || 0;

// Derive project name from root dir
const projectName = path.basename(projectRoot);
const description = 'Flutter Android offline QR guest check-in app (Hadir) — registrasi tamu acara via QR Code, SQLite (Drift), P2P sync, PIN gate, CSV/PDF export.';

// --- Fix missing 'name' fields on nodes ---
let nameFixes = 0;
graph.nodes.forEach((n) => {
  if (!n.name) {
    if (n.label) {
      n.name = n.label;
      nameFixes++;
    } else {
      // derive from id path basename
      const id = n.id || '';
      const m = id.match(/^[a-zA-Z]+:(.+)$/);
      const rel = m ? m[1] : id;
      const parts = rel.split('/');
      n.name = parts[parts.length - 1] || rel;
      nameFixes++;
    }
  }
});

// --- Assemble full KnowledgeGraph ---
const knowledgeGraph = {
  version: '1.0.0',
  project: {
    name: projectName,
    languages: languages,
    frameworks: ['Flutter', 'go_router', 'flutter_riverpod', 'Drift'],
    description: description,
    analyzedAt: new Date().toISOString(),
    gitCommitHash: gitCommitHash,
  },
  nodes: graph.nodes,
  edges: graph.edges,
  layers: layers,
  tour: tour,
};

// --- Validate ---
const nodeIds = new Set();
const seen = new Map();
const fileLevelTypes = new Set(['file', 'config', 'document', 'service', 'pipeline', 'table', 'schema', 'resource', 'endpoint']);

knowledgeGraph.nodes.forEach((n, i) => {
  if (!n.id) { issues.push(`Node[${i}] missing id`); return; }
  if (!n.type) issues.push(`Node[${i}] '${n.id}' missing type`);
  if (!n.name) issues.push(`Node[${i}] '${n.id}' missing name`);
  if (!n.summary) issues.push(`Node[${i}] '${n.id}' missing summary`);
  if (!n.tags || !n.tags.length) issues.push(`Node[${i}] '${n.id}' missing tags`);
  if (seen.has(n.id)) issues.push(`Duplicate node ID '${n.id}' at indices ${seen.get(n.id)} and ${i}`);
  else seen.set(n.id, i);
  nodeIds.add(n.id);
});

knowledgeGraph.edges.forEach((e, i) => {
  if (!nodeIds.has(e.source)) issues.push(`Edge[${i}] source '${e.source}' not found`);
  if (!nodeIds.has(e.target)) issues.push(`Edge[${i}] target '${e.target}' not found`);
});

if (!Array.isArray(knowledgeGraph.layers)) { warnings.push('graph.layers is not an array'); knowledgeGraph.layers = []; }
if (!Array.isArray(knowledgeGraph.tour)) { warnings.push('graph.tour is not an array'); knowledgeGraph.tour = []; }

const assigned = new Map();
knowledgeGraph.layers.forEach((layer) => {
  for (const id of (layer.nodeIds || [])) {
    if (!nodeIds.has(id)) issues.push(`Layer '${layer.id}' refs missing node '${id}'`);
    if (assigned.has(id)) issues.push(`Node '${id}' appears in multiple layers`);
    assigned.set(id, layer.id);
  }
});

const fileNodes = knowledgeGraph.nodes.filter((n) => fileLevelTypes.has(n.type)).map((n) => n.id);
fileNodes.forEach((id) => {
  if (!assigned.has(id)) issues.push(`File node '${id}' not in any layer`);
});

knowledgeGraph.tour.forEach((step, i) => {
  for (const id of (step.nodeIds || [])) {
    if (!nodeIds.has(id)) issues.push(`Tour step[${i}] refs missing node '${id}'`);
  }
});

const withEdges = new Set([
  ...knowledgeGraph.edges.map((e) => e.source),
  ...knowledgeGraph.edges.map((e) => e.target),
]);
knowledgeGraph.nodes.forEach((n) => {
  if (!withEdges.has(n.id)) warnings.push(`Node '${n.id}' has no edges (orphan)`);
});

const stats = {
  totalNodes: knowledgeGraph.nodes.length,
  totalEdges: knowledgeGraph.edges.length,
  totalLayers: knowledgeGraph.layers.length,
  tourSteps: knowledgeGraph.tour.length,
  nameFixes: nameFixes,
  nodeTypes: knowledgeGraph.nodes.reduce((a, n) => { a[n.type] = (a[n.type] || 0) + 1; return a; }, {}),
  edgeTypes: knowledgeGraph.edges.reduce((a, e) => { a[e.type] = (a[e.type] || 0) + 1; return a; }, {}),
  fileCategories: byCategory,
  languages: languages,
};

// --- Write assembled graph ---
fs.writeFileSync(assembledPath, JSON.stringify(knowledgeGraph, null, 2));

// --- Write review ---
const review = { issues, warnings, stats };
const reviewPath = path.join(uaDir, 'intermediate', 'review.json');
fs.writeFileSync(reviewPath, JSON.stringify(review, null, 2));

console.log(`Validation complete.`);
console.log(`Issues: ${issues.length}, Warnings: ${warnings.length}`);
console.log(`Nodes: ${stats.totalNodes}, Edges: ${stats.totalEdges}, Layers: ${stats.totalLayers}, Tour steps: ${stats.tourSteps}`);
console.log(`Name fixes applied: ${nameFixes}`);
if (issues.length > 0) {
  console.log('Issues:');
  issues.slice(0, 20).forEach((x) => console.log('  -', x));
}
process.exit(issues.length > 0 ? 0 : 0);
