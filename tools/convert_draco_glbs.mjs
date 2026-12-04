import { NodeIO } from '@gltf-transform/core';
import { KHRDracoMeshCompression } from '@gltf-transform/extensions';
import draco3d from 'draco3dgltf';
import { readdir, readFile, rename, rm, stat } from 'node:fs/promises';
import path from 'node:path';

const ASSET_ROOT = path.resolve('assets');
const DRACO_EXTENSION = 'KHR_draco_mesh_compression';

async function findGlbFiles(directory) {
  const files = [];
  let entries;
  try {
    entries = await readdir(directory, { withFileTypes: true });
  } catch (error) {
    if (error && error.code === 'ENOENT') return files;
    throw error;
  }

  for (const entry of entries) {
    const fullPath = path.join(directory, entry.name);
    if (entry.isDirectory()) {
      files.push(...await findGlbFiles(fullPath));
    } else if (entry.isFile() && entry.name.toLowerCase().endsWith('.glb')) {
      files.push(fullPath);
    }
  }
  return files;
}

function readGlbJson(buffer, filePath) {
  if (buffer.length < 20 || buffer.readUInt32LE(0) !== 0x46546c67) {
    throw new Error(`Not a valid GLB file: ${filePath}`);
  }
  if (buffer.readUInt32LE(4) !== 2) {
    throw new Error(`Unsupported GLB version in ${filePath}`);
  }

  const totalLength = buffer.readUInt32LE(8);
  let offset = 12;
  while (offset + 8 <= totalLength && offset + 8 <= buffer.length) {
    const chunkLength = buffer.readUInt32LE(offset);
    const chunkType = buffer.readUInt32LE(offset + 4);
    const chunkStart = offset + 8;
    const chunkEnd = chunkStart + chunkLength;
    if (chunkEnd > buffer.length) {
      throw new Error(`Corrupt GLB chunk in ${filePath}`);
    }
    if (chunkType === 0x4e4f534a) {
      return JSON.parse(buffer.subarray(chunkStart, chunkEnd).toString('utf8').trim());
    }
    offset = chunkEnd;
  }
  throw new Error(`GLB JSON chunk not found in ${filePath}`);
}

async function main() {
  const files = (await findGlbFiles(ASSET_ROOT)).sort();
  if (files.length === 0) {
    console.log('No GLB assets found under assets/.');
    return;
  }

  const dracoModule = await draco3d.createDecoderModule();
  const io = new NodeIO()
    .registerExtensions([KHRDracoMeshCompression])
    .registerDependencies({ 'draco3d.decoder': dracoModule });

  let convertedCount = 0;
  for (const filePath of files) {
    const originalBuffer = await readFile(filePath);
    const originalJson = readGlbJson(originalBuffer, filePath);
    const extensionNames = new Set([
      ...(originalJson.extensionsUsed ?? []),
      ...(originalJson.extensionsRequired ?? []),
    ]);
    if (!extensionNames.has(DRACO_EXTENSION)) {
      console.log(`Already Godot-compatible: ${filePath}`);
      continue;
    }

    console.log(`Decoding Draco geometry: ${filePath}`);
    const document = await io.read(filePath);
    const dracoExtension = document.getRoot().listExtensionsUsed()
      .find((extension) => extension.extensionName === DRACO_EXTENSION);
    if (!dracoExtension) {
      throw new Error(`Draco extension was declared but not decoded: ${filePath}`);
    }

    document.disposeExtension(DRACO_EXTENSION);
    const temporaryPath = `${filePath}.decompressed.tmp.glb`;
    try {
      await io.write(temporaryPath, document);
      const convertedBuffer = await readFile(temporaryPath);
      const convertedJson = readGlbJson(convertedBuffer, temporaryPath);
      const convertedExtensions = new Set([
        ...(convertedJson.extensionsUsed ?? []),
        ...(convertedJson.extensionsRequired ?? []),
      ]);
      if (convertedExtensions.has(DRACO_EXTENSION)) {
        throw new Error(`Draco extension remained after conversion: ${filePath}`);
      }

      await rename(temporaryPath, filePath);
      const newSize = (await stat(filePath)).size;
      console.log(
        `Converted ${filePath}: ${originalBuffer.length} -> ${newSize} bytes (Godot-compatible)`,
      );
      convertedCount += 1;
    } finally {
      await rm(temporaryPath, { force: true });
    }
  }

  console.log(`GLB compatibility conversion complete: ${convertedCount} asset(s) converted.`);
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
