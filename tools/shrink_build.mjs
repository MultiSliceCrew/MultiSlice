import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { closeSync, openSync, readSync, promises as fs } from "node:fs";
import path from "node:path";

const JUNK_NAMES = new Set([".ds_store", "thumbs.db", "desktop.ini", ".gitkeep", ".gitignore"]);
const JUNK_EXTENSIONS = new Set([
  ".pdb", ".ilk", ".exp", ".lib", ".a", ".orig", ".bak", ".tmp",
  ".psd", ".fla", ".xfl", ".xcf", ".kra", ".aseprite", ".ase", ".flp", ".blend", ".blend1", ".mmpz",
]);
const KEEP_DIRECTORIES = new Set(["mods"]);

function parseArgs(argv) {
  const options = { dir: null, platform: process.platform, report: null, dryRun: false, strip: true, top: 15 };
  for (let i = 0; i < argv.length; i++) {
    const arg = argv[i];
    if (arg === "--platform") options.platform = argv[++i];
    else if (arg === "--report") options.report = argv[++i];
    else if (arg === "--top") options.top = Number(argv[++i]) || 15;
    else if (arg === "--dry-run") options.dryRun = true;
    else if (arg === "--no-strip") options.strip = false;
    else if (!options.dir) options.dir = arg;
  }
  return options;
}

function human(bytes) {
  const units = ["B", "KB", "MB", "GB"];
  let value = bytes;
  let index = 0;
  while (value >= 1024 && index < units.length - 1) {
    value /= 1024;
    index++;
  }
  return `${value.toFixed(index === 0 ? 0 : 2)} ${units[index]}`;
}

async function walk(dir, files = []) {
  for (const entry of await fs.readdir(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) await walk(full, files);
    else if (entry.isFile()) files.push({ path: full, size: (await fs.stat(full)).size });
  }
  return files;
}

async function removeEmpty(dir, root) {
  let empty = true;
  for (const entry of await fs.readdir(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory() && !KEEP_DIRECTORIES.has(entry.name.toLowerCase())) {
      if (!(await removeEmpty(full, false))) empty = false;
    } else {
      empty = false;
    }
  }
  if (empty && !root) await fs.rmdir(dir).catch(() => {});
  return empty;
}

function isJunk(file) {
  const name = path.basename(file).toLowerCase();
  if (JUNK_NAMES.has(name) || name.endsWith("~")) return true;
  return JUNK_EXTENSIONS.has(path.extname(name));
}

function readMagic(file) {
  const buffer = Buffer.alloc(4);
  let fd;
  try {
    fd = openSync(file, "r");
    readSync(fd, buffer, 0, 4, 0);
    return buffer;
  } catch {
    return null;
  } finally {
    if (fd !== undefined) closeSync(fd);
  }
}

function isElf(file) {
  const magic = readMagic(file);
  return magic !== null && magic[0] === 0x7f && magic[1] === 0x45 && magic[2] === 0x4c && magic[3] === 0x46;
}

function findTool(name) {
  try {
    execFileSync(name, ["--version"], { stdio: "ignore" });
    return name;
  } catch {
    return null;
  }
}

async function stripElf(files, dryRun) {
  const strip = findTool("strip");
  if (!strip) return { count: 0, saved: 0 };
  let count = 0;
  let saved = 0;
  for (const file of files) {
    if (!isElf(file.path)) continue;
    if (dryRun) {
      count++;
      continue;
    }
    try {
      execFileSync(strip, ["--strip-unneeded", file.path], { stdio: "ignore" });
      const size = (await fs.stat(file.path)).size;
      if (size < file.size) {
        saved += file.size - size;
        count++;
      }
      file.size = size;
    } catch {}
  }
  return { count, saved };
}

async function duplicates(files) {
  const bySize = new Map();
  for (const file of files) {
    if (file.size < 4096) continue;
    const list = bySize.get(file.size) ?? [];
    list.push(file);
    bySize.set(file.size, list);
  }
  const groups = [];
  for (const list of bySize.values()) {
    if (list.length < 2) continue;
    const byHash = new Map();
    for (const file of list) {
      const hash = createHash("sha1").update(await fs.readFile(file.path)).digest("hex");
      const group = byHash.get(hash) ?? [];
      group.push(file);
      byHash.set(hash, group);
    }
    for (const group of byHash.values()) if (group.length > 1) groups.push(group);
  }
  return groups;
}

async function main() {
  const options = parseArgs(process.argv.slice(2));
  if (!options.dir) {
    console.log("Usage: node tools/shrink_build.mjs <build folder> [--platform linux|windows|mac] [--report file.json] [--dry-run] [--no-strip]");
    process.exit(1);
  }

  const root = path.resolve(options.dir);
  const started = Date.now();
  let files = await walk(root);
  const before = files.reduce((sum, file) => sum + file.size, 0);

  const removed = [];
  for (const file of files) {
    if (!isJunk(file.path)) continue;
    removed.push({ path: path.relative(root, file.path), size: file.size });
    if (!options.dryRun) await fs.rm(file.path, { force: true });
  }
  const removedSet = new Set(removed.map((file) => path.join(root, file.path)));
  files = files.filter((file) => !removedSet.has(file.path));
  if (!options.dryRun) await removeEmpty(root, true);

  const stripped = options.strip && options.platform.startsWith("linux") ? await stripElf(files, options.dryRun) : { count: 0, saved: 0 };

  const after = files.reduce((sum, file) => sum + file.size, 0);
  const removedSize = removed.reduce((sum, file) => sum + file.size, 0);

  const extensions = new Map();
  for (const file of files) {
    const extension = path.extname(file.path).toLowerCase() || "(none)";
    const entry = extensions.get(extension) ?? { count: 0, size: 0 };
    entry.count++;
    entry.size += file.size;
    extensions.set(extension, entry);
  }
  const byExtension = [...extensions.entries()].sort((a, b) => b[1].size - a[1].size);
  const largest = [...files].sort((a, b) => b.size - a.size).slice(0, options.top);
  const dupes = await duplicates(files);
  const duplicateWaste = dupes.reduce((sum, group) => sum + group[0].size * (group.length - 1), 0);

  console.log(`Build folder: ${root}`);
  console.log(`Before: ${human(before)}  After: ${human(after)}  Saved: ${human(before - after)}`);
  console.log(`Removed ${removed.length} junk files (${human(removedSize)})`);
  if (stripped.count) console.log(`Stripped ${stripped.count} native libraries (${human(stripped.saved)})`);
  console.log("Size by type:");
  for (const [extension, entry] of byExtension.slice(0, 10)) console.log(`  ${extension.padEnd(8)} ${String(entry.count).padStart(6)} files  ${human(entry.size)}`);
  console.log("Largest files:");
  for (const file of largest) console.log(`  ${human(file.size).padStart(10)}  ${path.relative(root, file.path)}`);
  if (dupes.length) console.log(`Identical files: ${dupes.length} groups, ${human(duplicateWaste)} could be shared`);
  console.log(`Done in ${((Date.now() - started) / 1000).toFixed(1)}s`);

  if (options.report) {
    const report = {
      folder: root,
      platform: options.platform,
      before,
      after,
      removed,
      stripped,
      byExtension: Object.fromEntries(byExtension),
      largest: largest.map((file) => ({ path: path.relative(root, file.path), size: file.size })),
      duplicates: dupes.map((group) => ({ size: group[0].size, files: group.map((file) => path.relative(root, file.path)) })),
    };
    await fs.writeFile(options.report, JSON.stringify(report, null, 2));
  }
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
