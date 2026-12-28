#!/usr/bin/env node
"use strict";
const fs = require("fs");
const path = require("path");

const [, , inputPath, outputPath] = process.argv;
if (!inputPath || !outputPath) {
  console.error("Usage: ua-arch-analyze.js <input.json> <output.json>");
  process.exit(1);
}

let data;
try {
  data = JSON.parse(fs.readFileSync(inputPath, "utf8"));
} catch (err) {
  console.error("Failed to read/parse input:", err.message);
  process.exit(1);
}

const { fileNodes = [], importEdges = [], allEdges = [] } = data;

// ---- A. Directory Grouping ----
function stripExtension(filename) {
  const idx = filename.lastIndexOf(".");
  return idx < 0 ? filename : filename.slice(0, idx);
}

// common path prefix across all file nodes
function commonPrefix(paths) {
  if (paths.length === 0) return "";
  let prefix = paths[0];
  for (let i = 1; i < paths.length; i++) {
    let j = 0;
    const max = Math.min(prefix.length, paths[i].length);
    while (j < max && prefix[j] === paths[i][j]) j++;
    prefix = prefix.slice(0, j);
    if (!prefix) break;
  }
  // cut at last "/" to keep whole directory segments
  const lastSlash = prefix.lastIndexOf("/");
  if (lastSlash < 0) return "";
  return prefix.slice(0, lastSlash + 1);
}

const filePaths = fileNodes
  .filter((n) => n.filePath)
  .map((n) => n.filePath);
const prefix = commonPrefix(filePaths);

function topGroup(filePath) {
  let rel = filePath;
  if (prefix && rel.startsWith(prefix)) rel = rel.slice(prefix.length);
  const seg = rel.split("/")[0];
  if (!seg) return "(root)";
  // flat structure: no "/" after prefix
  if (!rel.includes("/")) {
    return groupByExtension(seg);
  }
  return seg;
}

function groupByExtension(filename) {
  const base = stripExtension(filename).toLowerCase();
  if (base.includes("test") || base.includes("spec")) return "test";
  if (filename.endsWith(".config.js") || filename.endsWith(".config.ts") || base.includes("config")) return "config";
  return "root";
}

const directoryGroups = {};
for (const node of fileNodes) {
  const group = topGroup(node.filePath || node.id.split(":").slice(1).join(":"));
  if (!directoryGroups[group]) directoryGroups[group] = [];
  directoryGroups[group].push(node.id);
}

// drop empty groups
for (const k of Object.keys(directoryGroups)) {
  if (directoryGroups[k].length === 0) delete directoryGroups[k];
}

// ---- B. Node Type Grouping ----
const nodeTypeGroups = {};
for (const n of fileNodes) {
  if (!nodeTypeGroups[n.type]) nodeTypeGroups[n.type] = [];
  nodeTypeGroups[n.type].push(n.id);
}

// ---- C. Import Adjacency Matrix ----
const fanOut = {};
const fanIn = {};
const importsByFile = {};
for (const e of importEdges) {
  importsByFile[e.source] = (importsByFile[e.source] || 0) + 1;
  fanOut[e.source] = (fanOut[e.source] || 0) + 1;
  fanIn[e.target] = (fanIn[e.target] || 0) + 1;
}

const dirImportsFrom = {};
const dirImportsBy = {};
for (const e of importEdges) {
  const sNode = fileNodes.find((n) => n.id === e.source);
  const tNode = fileNodes.find((n) => n.id === e.target);
  if (!sNode || !tNode) continue;
  const sGroup = topGroup(sNode.filePath || sNode.id.split(":").slice(1).join(":"));
  const tGroup = topGroup(tNode.filePath || tNode.id.split(":").slice(1).join(":"));
  if (sGroup === tGroup) continue;
  if (!dirImportsFrom[sGroup]) dirImportsFrom[sGroup] = new Set();
  dirImportsFrom[sGroup].add(tGroup);
  if (!dirImportsBy[tGroup]) dirImportsBy[tGroup] = new Set();
  dirImportsBy[tGroup].add(sGroup);
}

const dirImportsFromObj = {};
for (const [k, v] of Object.entries(dirImportsFrom)) dirImportsFromObj[k] = [...v];
const dirImportsByObj = {};
for (const [k, v] of Object.entries(dirImportsBy)) dirImportsByObj[k] = [...v];

// ---- D. Cross-Category Dependency Analysis ----
const crossCategory = {};
for (const e of allEdges) {
  const sNode = fileNodes.find((n) => n.id === e.source);
  const tNode = fileNodes.find((n) => n.id === e.target);
  if (!sNode || !tNode) continue;
  const key = `${sNode.type} -> ${tNode.type} (${e.type})`;
  crossCategory[key] = (crossCategory[key] || 0) + 1;
}
const crossCategoryEdges = Object.entries(crossCategory).map(([key, count]) => {
  const [fromType, rest] = key.split(" -> ");
  const [toType, edgeType] = rest.split(" (");
  return { fromType, toType: toType.replace(")", ""), edgeType, count };
});

// ---- E. Inter-Group Import Frequency ----
const interGroup = {};
for (const e of importEdges) {
  const sNode = fileNodes.find((n) => n.id === e.source);
  const tNode = fileNodes.find((n) => n.id === e.target);
  if (!sNode || !tNode) continue;
  const sGroup = topGroup(sNode.filePath || sNode.id.split(":").slice(1).join(":"));
  const tGroup = topGroup(tNode.filePath || tNode.id.split(":").slice(1).join(":"));
  const key = `${sGroup} -> ${tGroup}`;
  interGroup[key] = (interGroup[key] || 0) + 1;
}
const interGroupImports = Object.entries(interGroup)
  .map(([key, count]) => {
    const [from, to] = key.split(" -> ");
    return { from, to, count };
  })
  .sort((a, b) => b.count - a.count);

// ---- F. Intra-Group Import Density ----
const intraGroupDensity = {};
for (const [group, ids] of Object.entries(directoryGroups)) {
  let internal = 0;
  let total = 0;
  const idSet = new Set(ids);
  for (const e of importEdges) {
    const sIn = idSet.has(e.source);
    const tIn = idSet.has(e.target);
    if (sIn || tIn) total++;
    if (sIn && tIn) internal++;
  }
  intraGroupDensity[group] = {
    internalEdges: internal,
    totalEdges: total,
    density: total === 0 ? 0 : internal / total,
  };
}

// ---- G. Directory Pattern Matching ----
const PATTERNS = [
  { re: /^(routes|api|controllers|endpoints|handlers)$/i, label: "api" },
  { re: /^(services|core|lib|domain|logic)$/i, label: "service" },
  { re: /^(models|db|data|persistence|repository|entities|migrations)$/i, label: "data" },
  { re: /^(components|views|pages|ui|layouts|screens)$/i, label: "ui" },
  { re: /^(middleware|plugins|interceptors|guards)$/i, label: "middleware" },
  { re: /^(utils|helpers|common|shared|tools)$/i, label: "utility" },
  { re: /^(config|constants|env|settings)$/i, label: "config" },
  { re: /^(__tests__|test|tests|spec|specs)$/i, label: "test" },
  { re: /^(types|interfaces|schemas|contracts|dtos)$/i, label: "types" },
  { re: /^(hooks)$/i, label: "hooks" },
  { re: /^(store|state|reducers|actions|slices)$/i, label: "state" },
  { re: /^(assets|static|public)$/i, label: "assets" },
  { re: /^(docs|documentation|wiki)$/i, label: "documentation" },
  { re: /^(deploy|deployment|infra|infrastructure)$/i, label: "infrastructure" },
  { re: /^(\.github|\.gitlab|\.circleci)$/i, label: "ci-cd" },
  { re: /^(k8s|kubernetes|helm|charts)$/i, label: "infrastructure" },
  { re: /^(terraform|tf)$/i, label: "infrastructure" },
  { re: /^(docker)$/i, label: "infrastructure" },
  { re: /^(sql|database|schema)$/i, label: "data" },
  { re: /^(management|commands)$/i, label: "config" },
  { re: /^(templatetags)$/i, label: "utility" },
  { re: /^(signals)$/i, label: "service" },
  { re: /^(serializers)$/i, label: "api" },
  { re: /^(cmd)$/i, label: "entry" },
  { re: /^(internal)$/i, label: "service" },
  { re: /^(pkg)$/i, label: "utility" },
  { re: /^(dto|request|response)$/i, label: "types" },
  { re: /^(entity)$/i, label: "data" },
  { re: /^(routers)$/i, label: "api" },
  { re: /^(composables)$/i, label: "service" },
  { re: /^(blueprints)$/i, label: "api" },
  { re: /^(mailers|jobs|channels)$/i, label: "service" },
  { re: /^(bin)$/i, label: "entry" },
];
function patternForDir(dir) {
  for (const p of PATTERNS) if (p.re.test(dir)) return p.label;
  return null;
}
function patternForFile(filePath) {
  const base = path.basename(filePath);
  const lower = base.toLowerCase();
  if (/(test|spec)\.|^test_|_test\.|_spec\.|Tests?\.|tests\.cs$/i.test(base)) return "test";
  if (/\.d\.ts$/i.test(base)) return "types";
  if (/^(index|__init__)\.(ts|js|py)$/i.test(base)) return "entry";
  if (lower === "manage.py") return "entry";
  if (/(wsgi|asgi)\.py$/i.test(base)) return "config";
  if (/^(Application|Program)\.(java|cs)$/i.test(base)) return "entry";
  if (base === "config.ru") return "entry";
  if (/^(Cargo\.toml|go\.mod|Gemfile|pom\.xml|build\.gradle|composer\.json)$/i.test(base)) return "config";
  if (/^Dockerfile|docker-compose\./i.test(base)) return "infrastructure";
  if (/\.(tf|tfvars)$/i.test(base)) return "infrastructure";
  if (/^\.github\/workflows\/|^gitlab-ci\.yml$|^Jenkinsfile$/i.test(base)) return "ci-cd";
  if (/\.sql$/i.test(base)) return "data";
  if (/\.(graphql|gql|proto)$/i.test(base)) return "types";
  if (/\.md$/i.test(base)) return "documentation";
  if (base === "Makefile") return "infrastructure";
  return null;
}

const patternMatches = {};
for (const group of Object.keys(directoryGroups)) patternMatches[group] = patternForDir(group);

// ---- H. Deployment Topology ----
const infraFiles = [];
for (const n of fileNodes) {
  const fp = n.filePath || "";
  const base = path.basename(fp).toLowerCase();
  const p = fp.toLowerCase();
  if (
    base === "dockerfile" ||
    /docker-compose\./.test(base) ||
    p.includes(".github/workflows/") ||
    base === "gitlab-ci.yml" ||
    base === "jenkinsfile" ||
    /\.tf$/.test(base) ||
    /\.tfvars$/.test(base)
  ) {
    infraFiles.push(fp || n.id);
  }
}
const hasDockerfile = infraFiles.some((f) => /dockerfile$/i.test(f));
const hasCompose = infraFiles.some((f) => /docker-compose/i.test(f));
const hasK8s = infraFiles.some((f) => /(k8s|kubernetes|helm|charts)/i.test(f));
const hasTerraform = infraFiles.some((f) => /\.(tf|tfvars)$/i.test(f));
const hasCI = infraFiles.some((f) => /(github|gitlab-ci|jenkins)/i.test(f));
const deploymentTopology = {
  hasDockerfile,
  hasCompose,
  hasK8s,
  hasTerraform,
  hasCI,
  infraFiles,
};

// ---- I. Data Pipeline ----
const dataPipeline = {
  schemaFiles: [],
  migrationFiles: [],
  dataModelFiles: [],
  apiHandlerFiles: [],
};
for (const n of fileNodes) {
  const fp = n.filePath || "";
  const base = path.basename(fp).toLowerCase();
  if (/\.sql$/i.test(fp) || /schema/i.test(base)) dataPipeline.schemaFiles.push(fp || n.id);
  if (/migration/i.test(fp) || /migrasi/i.test(fp)) dataPipeline.migrationFiles.push(fp || n.id);
  if (/model/i.test(base) && /\.dart$/i.test(fp)) dataPipeline.dataModelFiles.push(fp || n.id);
  if (/(screen|route|handler)/i.test(base) && /\.dart$/i.test(fp)) dataPipeline.apiHandlerFiles.push(fp || n.id);
}

// ---- J. Documentation Coverage ----
const groups = Object.keys(directoryGroups);
let groupsWithDocs = 0;
const undocumentedGroups = [];
for (const gname of groups) {
  const ids = directoryGroups[gname];
  const hasDoc = ids.some((id) => {
    const n = fileNodes.find((x) => x.id === id);
    return n && n.type === "document";
  });
  if (hasDoc) groupsWithDocs++;
  else undocumentedGroups.push(gname);
}
const docCoverage = {
  groupsWithDocs,
  totalGroups: groups.length,
  coverageRatio: groups.length === 0 ? 0 : groupsWithDocs / groups.length,
  undocumentedGroups,
};

// ---- K. Dependency Direction ----
const dirCounts = {};
for (const e of importEdges) {
  const sNode = fileNodes.find((n) => n.id === e.source);
  const tNode = fileNodes.find((n) => n.id === e.target);
  if (!sNode || !tNode) continue;
  const sGroup = topGroup(sNode.filePath || sNode.id.split(":").slice(1).join(":"));
  const tGroup = topGroup(tNode.filePath || tNode.id.split(":").slice(1).join(":"));
  const key = `${sGroup} -> ${tGroup}`;
  dirCounts[key] = (dirCounts[key] || 0) + 1;
}
const dependencyDirection = [];
for (const [key, count] of Object.entries(dirCounts)) {
  const [from, to] = key.split(" -> ");
  const reverseKey = `${to} -> ${from}`;
  const reverseCount = dirCounts[reverseKey] || 0;
  if (count > reverseCount) {
    dependencyDirection.push({ dependent: from, dependsOn: to });
  }
}

// ---- File Stats ----
const fileStats = {
  totalFileNodes: fileNodes.length,
  filesPerGroup: Object.fromEntries(Object.entries(directoryGroups).map(([k, v]) => [k, v.length])),
  nodeTypeCounts: Object.fromEntries(Object.entries(nodeTypeGroups).map(([k, v]) => [k, v.length])),
};

// ---- Fan In / Out ----
const fileFanIn = {};
const fileFanOut = {};
for (const e of importEdges) {
  fileFanIn[e.target] = (fileFanIn[e.target] || 0) + 1;
  fileFanOut[e.source] = (fileFanOut[e.source] || 0) + 1;
}

const results = {
  scriptCompleted: true,
  commonPrefix: prefix,
  directoryGroups,
  nodeTypeGroups,
  importEdges,
  fanOut,
  fanIn,
  dirImportsFrom: dirImportsFromObj,
  dirImportsBy: dirImportsByObj,
  crossCategoryEdges,
  interGroupImports,
  intraGroupDensity,
  patternMatches,
  deploymentTopology,
  dataPipeline,
  docCoverage,
  dependencyDirection,
  fileStats,
  fileFanIn,
  fileFanOut,
};

fs.writeFileSync(outputPath, JSON.stringify(results, null, 2));
console.log("done. groups:", Object.keys(directoryGroups).length, "fileNodes:", fileNodes.length);
process.exit(0);