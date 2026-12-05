/**
 * generate_icons.mjs
 * Converts app_icon.svg to all required Android mipmap PNG sizes.
 * Run: node scripts/generate_icons.mjs
 * Requires: sharp  (npm install sharp)
 */

import sharp from 'sharp';
import { readFileSync, mkdirSync } from 'fs';
import { resolve, dirname } from 'path';
import { fileURLToPath } from 'url';

const __dirname = dirname(fileURLToPath(import.meta.url));
const ROOT = resolve(__dirname, '..');

const SVG_PATH = resolve(ROOT, 'mobile/assets/images/app_icon.svg');
const RES_DIR  = resolve(ROOT, 'mobile/android/app/src/main/res');

const svgBuffer = readFileSync(SVG_PATH);

const densities = [
  // { dir,         legacySize, adaptiveSize }
  { dir: 'mipmap-mdpi',    legacy: 48,  adaptive: 108 },
  { dir: 'mipmap-hdpi',    legacy: 72,  adaptive: 162 },
  { dir: 'mipmap-xhdpi',   legacy: 96,  adaptive: 216 },
  { dir: 'mipmap-xxhdpi',  legacy: 144, adaptive: 324 },
  { dir: 'mipmap-xxxhdpi', legacy: 192, adaptive: 432 },
];

async function renderIcon(svgBuf, size, outPath) {
  await sharp(svgBuf, { density: 300 })
    .resize(size, size, {
      fit: 'cover',
      kernel: sharp.kernel.lanczos3,
    })
    .png({ compressionLevel: 9, adaptiveFiltering: true })
    .toFile(outPath);
  console.log(`  ✓ ${outPath.replace(ROOT + '/', '')}  (${size}×${size})`);
}

async function main() {
  console.log('🎨 Generating Android icons from SVG source...\n');

  for (const { dir, legacy, adaptive } of densities) {
    const dirPath = resolve(RES_DIR, dir);
    mkdirSync(dirPath, { recursive: true });

    console.log(`📁 ${dir}`);

    await renderIcon(svgBuffer, legacy,   resolve(dirPath, 'ic_launcher.png'));
    await renderIcon(svgBuffer, adaptive, resolve(dirPath, 'ic_launcher_foreground.png'));
  }

  console.log('\n✅ All icons generated successfully!');
}

main().catch(err => { console.error('❌ Error:', err); process.exit(1); });
