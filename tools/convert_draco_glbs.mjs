import { NodeIO } from '@gltf-transform/core';
import { EXTTextureWebP, KHRONOS_EXTENSIONS } from '@gltf-transform/extensions';
import draco3d from 'draco3dgltf';
import sharp from 'sharp';
import { readdir, readFile, rename, rm, stat } from 'node:fs/promises';
import path from 'node:path';

const ASSET_ROOT = path.resolve('assets');
const DRACO_EXTENSION = 'KHR_draco_mesh_compression';
const WEBP_EXTENSION = 'EXT_texture_webp';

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
  if (totalLength !== buffer.length) {
    throw new Error(`GLB length does not match its header: ${filePath}`);
  }

  let offset = 12;
  while (offset + 8 <= totalLength) {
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
    .registerExtensions([...KHRONOS_EXTENSIONS, EXTTextureWebP])
    .registerDependencies({ 'draco3d.decoder': dracoModule });

  let convertedCount = 0;
  let webpTextureCount = 0;
  for (const filePath of files) {
    const originalBuffer = await readFile(filePath);
    const originalJson = readGlbJson(originalBuffer, filePath);
    const extensionNames = new Set([
      ...(originalJson.extensionsUsed ?? []),
      ...(originalJson.extensionsRequired ?? []),
    ]);
    const needsDraco = extensionNames.has(DRACO_EXTENSION);
    const needsWebP = extensionNames.has(WEBP_EXTENSION) ||
      (originalJson.images ?? []).some((image) => image.mimeType === 'image/webp');
    if (!needsDraco && !needsWebP) {
      console.log(`Already Godot-compatible: ${filePath}`);
      continue;
    }

    console.log(`Converting unsupported glTF extensions in: ${filePath}`);
    const document = await io.read(filePath);
    const root = document.getRoot();

    if (needsDraco) {
      const dracoExtension = root.listExtensionsUsed()
        .find((extension) => extension.extensionName === DRACO_EXTENSION);
      if (!dracoExtension) {
        throw new Error(`Draco extension was declared but not decoded: ${filePath}`);
      }
      document.disposeExtension(DRACO_EXTENSION);
    }

    for (const texture of root.listTextures()) {
      if (texture.getMimeType() !== 'image/webp') continue;
      const image = texture.getImage();
      if (!image || image.byteLength === 0) {
        throw new Error(`WebP texture has no embedded image data: ${filePath}`);
      }
      const pngImage = await sharp(Buffer.from(image)).png().toBuffer();
      texture.setImage(pngImage);
      texture.setMimeType('image/png');
      webpTextureCount += 1;
      console.log(`Converted WebP texture to PNG: ${texture.getName() || '(unnamed)'}`);
    }

    if (root.listTextures().some((texture) => texture.getMimeType() === 'image/webp')) {
      throw new Error(`A WebP texture remained after conversion: ${filePath}`);
    }
    if (root.listExtensionsUsed().some((extension) => extension.extensionName === WEBP_EXTENSION)) {
      document.disposeExtension(WEBP_EXTENSION);
    }

    const temporaryPath = `${filePath}.decompressed.tmp.glb`;
    try {
      await io.write(temporaryPath, document);
      const convertedBuffer = await readFile(temporaryPath);
      const convertedJson = readGlbJson(convertedBuffer, temporaryPath);
      const convertedExtensions = new Set([
        ...(convertedJson.extensionsUsed ?? []),
        ...(convertedJson.extensionsRequired ?? []),
      ]);
      if (convertedExtensions.has(DRACO_EXTENSION) || convertedExtensions.has(WEBP_EXTENSION)) {
        throw new Error(`Unsupported Draco/WebP extension remained after conversion: ${filePath}`);
      }
      if ((convertedJson.images ?? []).some((image) => image.mimeType === 'image/webp')) {
        throw new Error(`A WebP image MIME type remained after conversion: ${filePath}`);
      }

      await rename(temporaryPath, filePath);
      const newSize = (await stat(filePath)).size;
      console.log(`Converted ${filePath}: ${originalBuffer.length} -> ${newSize} bytes (Godot-compatible)`);
      convertedCount += 1;
    } finally {
      await rm(temporaryPath, { force: true });
    }
  }

  console.log(`GLB compatibility conversion complete: ${convertedCount} asset(s) converted, ${webpTextureCount} WebP texture(s) converted to PNG.`);
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
