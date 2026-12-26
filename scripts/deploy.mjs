// Send only each browser app to its own Vercel project, without TV assets,
// credentials, build output or dependencies from the other workspace.
import { cpSync, existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { execFileSync } from 'node:child_process'
import { fileURLToPath } from 'node:url'

process.chdir(fileURLToPath(new URL('..', import.meta.url)))
const projects = { controller: 'stubespiel', web: 'stubespiel-web' }
const args = process.argv.slice(2)
const selected = args.filter(arg => arg in projects)
if (args.some(arg => !Object.hasOwn(projects,arg) && arg !== '--prod')) throw Error('Expected [controller] [web] [--prod]')
for (const name of selected.length ? selected : Object.keys(projects)) {
  const target = mkdtempSync(join(tmpdir(), 'stubespiel-'+name+'-'))
  const run = (command, parameters) => execFileSync(command, parameters, { cwd:target, stdio:'inherit' })
  try {
    const link = name+'/.vercel/project.json'
    if (!existsSync(link) || JSON.parse(readFileSync(link)).projectName !== projects[name])
      throw Error('Link '+name+' to '+projects[name]+' first. See docs/release.md.')
    const paths = name==='web'
      ? ['app','public','Landing.tsx','config.ts','copy.ts','games.json','next.config.ts','proxy.ts']
      : ['api','index.html','src','public','vite.config.ts']
    for (const path of [...paths,'package.json','tsconfig.json','vercel.json','.vercel/project.json'])
      cpSync(join(name,path),join(target,path),{recursive:true})
    // Pin direct versions to those installed and tested by npm ci.
    const manifest = JSON.parse(readFileSync(join(target,'package.json')))
    const lock = JSON.parse(readFileSync('package-lock.json')).packages
    for (const deps of [manifest.dependencies,manifest.devDependencies])
      for (const dependency of Object.keys(deps))
        deps[dependency]=(lock[name+'/node_modules/'+dependency] ?? lock['node_modules/'+dependency]).version
    writeFileSync(join(target,'package.json'), JSON.stringify(manifest,null,2))
    run('npm',['install','--package-lock-only','--ignore-scripts','--no-fund','--no-audit'])
    run('vercel',['deploy','--yes',...(args.includes('--prod')?['--prod']:[])])
  } finally { rmSync(target,{recursive:true,force:true}) }
}
