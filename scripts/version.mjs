import { readFileSync, writeFileSync } from 'node:fs'

const version = process.argv[2]
if (!/^(0|[1-9]\d{0,7})\.(0|[1-9]\d{0,7})\.(0|[1-9]\d{0,7})$/.test(version))
  throw Error('Expected a stable version, e.g. npm run version:game -- 1.0.1')
const load = path => JSON.parse(readFileSync(path,'utf8'))
const save = (path, data) => writeFileSync(path, JSON.stringify(data,null,2)+'\n')
const root=load('package.json')
const lock=load('package-lock.json')
const app=readFileSync('godot/project.godot','utf8')
if (!app.includes('config/version="'+root.version+'"')) throw Error('Version mismatch')
const next = version.split('.').map(Number)
const change = root.version.split('.').map((n,i)=>next[i]-Number(n)).find(Boolean)
if(!change || change<0) throw Error('Choose a newer version')
// Keep the source ZIP and clone instructions on the same tag as the downloads.
const sourceLinks = ['README.md','docs/build-from-source.md','web/config.ts'].map(file => {
  const text = readFileSync(file,'utf8')
  if (!text.includes('v'+root.version)) throw Error('Missing source tag in '+file)
  return [file,text.replaceAll('v'+root.version,'v'+version)]
})
for (const [file, text] of sourceLinks) writeFileSync(file,text)
writeFileSync('godot/project.godot', app.replace('config/version="'+root.version+'"','config/version="'+version+'"'))
root.version=lock.version=lock.packages[''].version=version
save('package.json',root)
save('package-lock.json',lock)
