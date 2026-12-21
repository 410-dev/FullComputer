#!/usr/bin/env node
// Packs an unpacked Chrome extension into a CRX3 file signed with an RSA key, and writes the update manifest that
// Chrome's ExtensionInstallForcelist policy points to. No dependencies (Node 22+).
//
//   node pack-crx.mjs <extension dir> <key.pem> <out dir> <codebase base URL>
//
// Creates <out>/extension.crx and <out>/updates.xml and prints {"id","version"}. The key is created when missing and
// kept, so the extension ID stays the same across rebuilds. The manifest's "key" (the development ID) is dropped: the
// packed extension's ID comes from this key.
import { createHash, createPrivateKey, createPublicKey, generateKeyPairSync, sign } from "node:crypto";
import { existsSync, mkdirSync, readFileSync, readdirSync, statSync, writeFileSync } from "node:fs";
import { join, relative, sep } from "node:path";
import { crc32, deflateRawSync } from "node:zlib";

const [dir, pemPath, outDir, codebase] = process.argv.slice(2);
if (!dir || !pemPath || !outDir || !codebase) {
  console.error("usage: pack-crx.mjs <extension dir> <key.pem> <out dir> <codebase base URL>");
  process.exit(2);
}

if (!existsSync(pemPath)) {
  const { privateKey } = generateKeyPairSync("rsa", { modulusLength: 2048 });
  writeFileSync(pemPath, privateKey.export({ type: "pkcs8", format: "pem" }), { mode: 0o600 });
}
const key = createPrivateKey(readFileSync(pemPath));
const spki = createPublicKey(key).export({ type: "spki", format: "der" });
const crxId = createHash("sha256").update(spki).digest().subarray(0, 16);
const id = [...crxId.toString("hex")].map((c) => String.fromCharCode(97 + parseInt(c, 16))).join("");

// ---- zip (deflate), files in a stable order
function files(root) {
  const out = [];
  const walk = (d) => {
    for (const name of readdirSync(d).sort()) {
      const p = join(d, name);
      if (statSync(p).isDirectory()) walk(p);
      else out.push(p);
    }
  };
  walk(root);
  return out;
}
const u16 = (n) => { const b = Buffer.alloc(2); b.writeUInt16LE(n); return b; };
const u32 = (n) => { const b = Buffer.alloc(4); b.writeUInt32LE(n >>> 0); return b; };
const locals = [], centrals = [];
let offset = 0;
let version = "0";
for (const path of files(dir)) {
  const name = relative(dir, path).split(sep).join("/");
  let data = readFileSync(path);
  if (name === "manifest.json") {
    const manifest = JSON.parse(data.toString("utf8"));
    delete manifest.key;
    version = manifest.version;
    data = Buffer.from(JSON.stringify(manifest, null, 2));
  }
  const packed = deflateRawSync(data, { level: 9 });
  const nameBuf = Buffer.from(name, "utf8");
  const crc = crc32(data);
  const head = Buffer.concat([u32(0x04034b50), u16(20), u16(0x0800), u16(8), u16(0), u16(0x21), u32(crc), u32(packed.length), u32(data.length), u16(nameBuf.length), u16(0), nameBuf]);
  locals.push(head, packed);
  centrals.push(Buffer.concat([u32(0x02014b50), u16(20), u16(20), u16(0x0800), u16(8), u16(0), u16(0x21), u32(crc), u32(packed.length), u32(data.length), u16(nameBuf.length), u16(0), u16(0), u16(0), u16(0), u32(0), u32(offset), nameBuf]));
  offset += head.length + packed.length;
}
const central = Buffer.concat(centrals);
const zip = Buffer.concat([...locals, central, u32(0x06054b50), u16(0), u16(0), u16(centrals.length), u16(centrals.length), u32(central.length), u32(offset), u16(0)]);

// ---- CRX3: "Cr24", version 3, header length, CrxFileHeader (protobuf), zip
const varint = (n) => { const out = []; while (n > 127) { out.push((n & 127) | 128); n >>>= 7; } out.push(n); return Buffer.from(out); };
const field = (num, bytes) => Buffer.concat([varint((num << 3) | 2), varint(bytes.length), bytes]);
const signedData = field(1, crxId); // SignedData { crx_id = 1 }
const signature = sign("sha256", Buffer.concat([Buffer.from("CRX3 SignedData\x00", "binary"), u32(signedData.length), signedData, zip]), key);
const header = Buffer.concat([field(2, Buffer.concat([field(1, spki), field(2, signature)])), field(10000, signedData)]);
const crx = Buffer.concat([Buffer.from("Cr24"), u32(3), u32(header.length), header, zip]);

mkdirSync(outDir, { recursive: true });
writeFileSync(join(outDir, "extension.crx"), crx);
writeFileSync(
  join(outDir, "updates.xml"),
  `<?xml version='1.0' encoding='UTF-8'?>\n<gupdate xmlns='http://www.google.com/update2/response' protocol='2.0'>\n  <app appid='${id}'>\n    <updatecheck codebase='${codebase.replace(/\/+$/, "")}/extension.crx' version='${version}' />\n  </app>\n</gupdate>\n`,
);
writeFileSync(join(outDir, "id"), id + "\n");
console.log(JSON.stringify({ id, version }));
