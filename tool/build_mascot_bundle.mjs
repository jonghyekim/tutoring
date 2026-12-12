// 모바일 앱용 마스코트 묶음 파일을 만든다.
//
//   node tool/build_mascot_bundle.mjs
//
// web/mascot/ 의 파일들(mascot.js, hamster.js, exercises.js, Three.js)을
// assets/mascot/mascot.bundle.js 하나로 묶는다. 웹은 파일을 따로따로 불러오지만,
// 앱 안의 WebView 는 그렇게 불러오지 못하기 때문에 한 파일이 필요하다.
//
// web/mascot/ 의 파일을 고쳤으면 이 스크립트를 다시 돌려야 한다. 안 돌리면
// test/mascot_bundle_test.dart 가 실패해서 알려 준다.
//
// 묶는 일은 오픈소스 도구 esbuild 가 한다. 처음 돌릴 때 npx 가 내려받아도
// 되는지 묻는다. 이미 설치된 esbuild 를 쓰려면:
//
//   ESBUILD_BIN=/path/to/esbuild node tool/build_mascot_bundle.mjs

import { execFileSync } from 'node:child_process';
import { copyFileSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join, relative, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const ESBUILD_VERSION = '0.27.0';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const entry = 'web/mascot/mascot.js';
const three = './web/mascot/vendor/three/build/three.module.js';
const outFile = 'assets/mascot/mascot.bundle.js';
const licenseFrom = 'web/mascot/vendor/three/LICENSE';
const licenseTo = 'assets/mascot/THREE_LICENSE.txt';

/**
 * 파일 내용의 지문(FNV-1a 32비트, 16진수 8자리). 줄바꿈 방식(CRLF / LF)이
 * 달라도 같은 값이 나오게 CR 은 건너뛴다. test/mascot_bundle_test.dart 가
 * 같은 계산을 한다.
 */
function fingerprint(bytes) {
  let hash = 0x811c9dc5;
  for (const byte of bytes) {
    if (byte === 13) continue;
    hash = Math.imul(hash ^ byte, 0x01000193) >>> 0;
  }
  return hash.toString(16).padStart(8, '0');
}

const work = mkdtempSync(join(tmpdir(), 'mascot-bundle-'));
try {
  const built = join(work, 'bundle.js');
  const meta = join(work, 'meta.json');
  const args = [
    entry,
    '--bundle',
    '--format=iife',
    '--global-name=MascotBundle',
    `--alias:three=${three}`,
    '--minify',
    '--target=es2020',
    '--legal-comments=eof',
    `--metafile=${meta}`,
    `--outfile=${built}`,
  ];
  const esbuild = process.env.ESBUILD_BIN;
  if (esbuild) {
    execFileSync(esbuild, args, { cwd: root, stdio: 'inherit' });
  } else {
    execFileSync('npx', [`esbuild@${ESBUILD_VERSION}`, ...args], { cwd: root, stdio: 'inherit' });
  }

  // 묶음에 들어간 파일마다 지문을 남긴다. 첫 줄 하나에 다 적는다.
  const inputs = Object.keys(JSON.parse(readFileSync(meta, 'utf8')).inputs)
    .map((path) => relative(root, resolve(root, path)).split('\\').join('/'))
    .sort();
  const sources = {};
  for (const path of inputs) {
    sources[path] = fingerprint(readFileSync(join(root, path)));
  }
  const banner = `/* mascot-bundle ${JSON.stringify(sources)} */\n`;
  writeFileSync(join(root, outFile), banner + readFileSync(built, 'utf8'));
  copyFileSync(join(root, licenseFrom), join(root, licenseTo));

  console.log(`${outFile} 을(를) 만들었어요. 묶인 파일:`);
  for (const path of inputs) console.log(`  ${path}`);
} finally {
  rmSync(work, { recursive: true, force: true });
}
