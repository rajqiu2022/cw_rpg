import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";


function argument(name) {
  const index = process.argv.indexOf(name);
  if (index < 0 || index + 1 >= process.argv.length) {
    throw new Error(`Missing required argument: ${name}`);
  }
  return path.resolve(process.argv[index + 1]);
}


function sha256(buffer) {
  return crypto.createHash("sha256").update(buffer).digest("hex");
}


const manifestPath = argument("--manifest");
const sourcePath = argument("--source");
const outputPath = argument("--output");
const manifest = JSON.parse(fs.readFileSync(manifestPath, "utf8"));
if (manifest?.features?.threads !== false || manifest?.features?.wasmExceptions !== false) {
  throw new Error("Bundled WeChat runtime must disable threads and Wasm exceptions");
}
const compressed = fs.readFileSync(sourcePath);
const expectedHash = String(manifest?.artifacts?.["godot.wasm.br"]?.sha256 || "").toLowerCase();
if (!expectedHash || sha256(compressed) !== expectedHash) {
  throw new Error("Bundled WeChat runtime hash mismatch");
}
const wasm = zlib.brotliDecompressSync(compressed);
if (!wasm.subarray(0, 8).equals(Buffer.from([0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00]))) {
  throw new Error("Bundled WeChat runtime is not a valid Wasm module");
}
fs.mkdirSync(path.dirname(outputPath), { recursive: true });
fs.writeFileSync(outputPath, wasm);
console.log(`Prepared no-EH WeChat runtime: ${outputPath} (${wasm.length} bytes)`);
