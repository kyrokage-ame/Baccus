"use strict";
const fs = require("fs");
const path = require("path");
const zlib = require("zlib");
const convert = require(path.join(__dirname, "..", "extensions", "framework", "convert.js"));

const CRC_TABLE = (() => {
  const table = new Int32Array(256);
  for (let n = 0; n < 256; n++) {
    let c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    table[n] = c;
  }
  return table;
})();

function crc32(buf) {
  let c = 0xffffffff;
  for (let i = 0; i < buf.length; i++) {
    c = CRC_TABLE[(c ^ buf[i]) & 0xff] ^ (c >>> 8);
  }
  return (c ^ 0xffffffff) >>> 0;
}

function zipRead(data, offset) {
  let eocd = -1;
  for (let i = data.length - 22; i >= 0 && i > data.length - 66000; i--) {
    if (data.readUInt32LE(i) === 0x06054b50) { eocd = i; break; }
  }
  if (eocd < 0) throw new Error("zip end not found");
  const count = data.readUInt16LE(eocd + 10);
  let pos = offset + data.readUInt32LE(eocd + 16);
  const entries = {};
  let total = 0;
  for (let n = 0; n < count; n++) {
    if (pos + 46 > data.length || data.readUInt32LE(pos) !== 0x02014b50) {
      throw new Error("zip central directory broken");
    }
    const method = data.readUInt16LE(pos + 10);
    const compSize = data.readUInt32LE(pos + 20);
    const nameLen = data.readUInt16LE(pos + 28);
    const extraLen = data.readUInt16LE(pos + 30);
    const commentLen = data.readUInt16LE(pos + 32);
    const localOff = offset + data.readUInt32LE(pos + 42);
    const name = data.toString("utf8", pos + 46, pos + 46 + nameLen)
      .replace(/\\/g, "/");
    pos += 46 + nameLen + extraLen + commentLen;
    if (!name || name.endsWith("/") || name.startsWith("/") ||
        name.startsWith("../") || name.includes("/../")) continue;
    if (localOff + 30 > data.length ||
        data.readUInt32LE(localOff) !== 0x04034b50) {
      throw new Error("zip local header broken: " + name);
    }
    const lNameLen = data.readUInt16LE(localOff + 26);
    const lExtraLen = data.readUInt16LE(localOff + 28);
    const start = localOff + 30 + lNameLen + lExtraLen;
    const comp = data.subarray(start, start + compSize);
    let raw;
    if (method === 0) raw = Buffer.from(comp);
    else if (method === 8) raw = zlib.inflateRawSync(comp);
    else throw new Error("zip method unsupported: " + method);
    total += raw.length;
    if (total > 300 * 1024 * 1024) throw new Error("展開後のサイズが大きすぎます");
    entries[name] = raw;
    if (Object.keys(entries).length > 20000) throw new Error("ファイル数が多すぎます");
  }
  if (!Object.keys(entries).length) throw new Error("パッケージを展開できません");
  return entries;
}

function zipWrite(entries) {
  const chunks = [];
  const central = [];
  let offset = 0;
  for (const name of Object.keys(entries)) {
    const raw = Buffer.isBuffer(entries[name])
      ? entries[name] : Buffer.from(entries[name]);
    const comp = zlib.deflateRawSync(raw, { level: 6 });
    const useComp = comp.length < raw.length;
    const body = useComp ? comp : raw;
    const method = useComp ? 8 : 0;
    const nameBuf = Buffer.from(name, "utf8");
    const crc = crc32(raw);
    const local = Buffer.alloc(30);
    local.writeUInt32LE(0x04034b50, 0);
    local.writeUInt16LE(20, 4);
    local.writeUInt16LE(0x800, 6);
    local.writeUInt16LE(method, 8);
    local.writeUInt32LE(crc, 14);
    local.writeUInt32LE(body.length, 18);
    local.writeUInt32LE(raw.length, 22);
    local.writeUInt16LE(nameBuf.length, 26);
    chunks.push(local, nameBuf, body);
    const cen = Buffer.alloc(46);
    cen.writeUInt32LE(0x02014b50, 0);
    cen.writeUInt16LE(20, 4);
    cen.writeUInt16LE(20, 6);
    cen.writeUInt16LE(0x800, 8);
    cen.writeUInt16LE(method, 10);
    cen.writeUInt32LE(crc, 16);
    cen.writeUInt32LE(body.length, 20);
    cen.writeUInt32LE(raw.length, 24);
    cen.writeUInt16LE(nameBuf.length, 28);
    cen.writeUInt32LE(offset, 42);
    central.push(cen, nameBuf);
    offset += local.length + nameBuf.length + body.length;
  }
  const centralSize = central.reduce((sum, b) => sum + b.length, 0);
  const eocd = Buffer.alloc(22);
  eocd.writeUInt32LE(0x06054b50, 0);
  eocd.writeUInt16LE(Object.keys(entries).length, 8);
  eocd.writeUInt16LE(Object.keys(entries).length, 10);
  eocd.writeUInt32LE(centralSize, 12);
  eocd.writeUInt32LE(offset, 16);
  return Buffer.concat(chunks.concat(central, [eocd]));
}

function readDirectory(dir) {
  const entries = {};
  const walk = (current, rel) => {
    for (const item of fs.readdirSync(current, { withFileTypes: true })) {
      const full = path.join(current, item.name);
      const name = rel ? rel + "/" + item.name : item.name;
      if (item.isDirectory()) walk(full, name);
      else if (item.isFile()) entries[name] = fs.readFileSync(full);
    }
  };
  walk(dir, "");
  return entries;
}

function seedFromName(name) {
  const seed = String(name || "extension").toLowerCase()
    .replace(/\.(xpi|crx|zip|baccus-ext)$/, "")
    .replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "");
  return seed || "extension";
}

function convertFile(input, output, options) {
  options = options || {};
  const seed = options.seed || seedFromName(path.basename(input));
  let entries;
  let signed = false;
  let raw = null;
  if (fs.statSync(input).isDirectory()) {
    entries = readDirectory(input);
  } else {
    raw = fs.readFileSync(input);
    const offset = convert.crxZipOffset(raw);
    if (offset < 0) throw new Error("対応していないパッケージ形式です");
    entries = zipRead(raw, offset);
    signed = !!(entries["META-INF/mozilla.rsa"] || entries["META-INF/mozilla.sf"]);
  }
  if (signed && !options.force) {
    fs.writeFileSync(output, raw);
    const manifest = convert.parseManifest(entries["manifest.json"].toString("utf8"));
    return { signed: true, manifest, warnings: [],
      id: manifest.browser_specific_settings &&
        manifest.browser_specific_settings.gecko &&
        manifest.browser_specific_settings.gecko.id,
      entries: Object.keys(entries).length, bytes: raw.length };
  }
  const result = convert.convertEntries(entries, seed, options);
  const zip = zipWrite(result.entries);
  fs.writeFileSync(output, zip);
  return { signed: false, manifest: result.manifest, warnings: result.warnings,
    id: result.manifest.browser_specific_settings.gecko.id,
    entries: Object.keys(result.entries).length, bytes: zip.length };
}

if (require.main === module) {
  const args = process.argv.slice(2);
  const force = args.includes("--force");
  const seedArg = args.find((a) => a.startsWith("--seed="));
  const positional = args.filter((a) => !a.startsWith("--"));
  if (positional.length !== 2) {
    console.error("usage: node scripts/convert_ext.js [--force] [--seed=name] input output.xpi");
    process.exit(2);
  }
  try {
    const result = convertFile(positional[0], positional[1],
      { force, seed: seedArg ? seedArg.slice(7) : undefined });
    console.log(JSON.stringify({
      signed: result.signed,
      name: result.manifest.name,
      version: result.manifest.version,
      manifest_version: result.manifest.manifest_version,
      id: result.id,
      entries: result.entries,
      bytes: result.bytes,
      warnings: result.warnings
    }, null, 1));
  } catch (error) {
    console.error(String(error && error.message || error));
    process.exit(1);
  }
}

module.exports = { crc32, zipRead, zipWrite, readDirectory, seedFromName, convertFile };
