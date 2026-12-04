// Completa la distribuzione Flutter con le stesse risorse della build iOS.
import {copyFile, mkdir, readFile, readdir, writeFile} from 'node:fs/promises';
import {join, resolve} from 'node:path';
import {fileURLToPath} from 'node:url';
const repo = fileURLToPath(new URL('../../', import.meta.url));
const dest = resolve(process.argv[2] || join(repo, 'gioco'), 'assets/assets');
async function copia(dir, out) {
  await mkdir(out, {recursive:true});
  for (const voce of await readdir(dir, {withFileTypes:true})) {
    const src = join(dir, voce.name), target = join(out, voce.name);
    if (voce.isDirectory()) { await copia(src, target); continue; }
    if (voce.name === 'affinita.bin') {
      const bytes = await readFile(src);
      const meta = Math.ceil(bytes.length / 2);
      await writeFile(target + '.0', bytes.subarray(0, meta));
      await writeFile(target + '.1', bytes.subarray(meta));
    } else {
      await copyFile(src, target);
    }
  }
}
await copia(join(repo, 'apps/gioco/assets'), dest);
