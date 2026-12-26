import { expect, it } from 'vitest'
import { renderToStaticMarkup } from 'react-dom/server'
import { readFileSync } from 'node:fs'
import { Landing } from './Landing'
import { packages, detectDesktop, downloadBase, languages, joinUrl, language, native } from './config'
import { copy } from './copy'
import catalog from './games.json'

it.each(languages)('pre-renders the %s entry point with both user paths', lang => {
  const i=languages.indexOf(lang)
  const html=renderToStaticMarkup(<Landing lang={lang}/>)
  for (const content of [copy.sofa[i],copy.download[i],copy.join[i],native[i],copy.setup[i]]) expect(html).toContain(content)
  expect(html).toContain('eisstock.webp')
  expect(html).toContain('/setup.webp')
  expect(readFileSync('public/setup.webp').length).toBeGreaterThan(1000)
  expect(joinUrl(lang,' abCd ')).toEqual('https://stubespiel.vercel.app/?r=ABCD&lang='+lang)
})
it('limits redirects to valid rooms on our controller',()=>{
  expect(joinUrl('en','AAAA&lang=fr')).toBeNull()
  expect(joinUrl('en','')).toBeNull()
  expect(language('fr-CH')).toBe('fr')
  expect(language('../en')).toBeUndefined()
})
it('includes the full game catalogue, credits, localized titles and imagery',()=>{
  expect(catalog).toHaveLength(21)
  for(const game of catalog){
    expect(game.title).toHaveLength(5)
    expect(game.desc).toHaveLength(5)
    expect(readFileSync('public/covers/'+game.id+'.jpg').length).toBeGreaterThan(1000)
    if(game.photo) expect(readFileSync('public/'+game.id+'.webp').length).toBeGreaterThan(1000)
  }
})

it.each(languages)('offers complete desktop downloads and localized help in %s', lang => {
  const html=renderToStaticMarkup(<Landing lang={lang}/>)
  expect(html).toContain('href="#download"')
  expect(html).toContain('id="download"')
  for(const item of packages) {
    expect(html).toContain('href="'+downloadBase+item.file+'"')
    expect(html).toContain(copy.downloadFor[languages.indexOf(lang)].replace('{os}',item.name))
    expect(html).toContain('data-os="'+item.os+'"')
    expect(html).toContain(copy[item.os][languages.indexOf(lang)])
    expect(readFileSync('../godot/core/updates.gd','utf-8')).toContain('"'+item.file+'"')
  }
})
it('recommends desktop packages only for matching systems', () => {
  expect(detectDesktop('Windows NT 10.0; Win64; x64', 2)).toBe('windows')
  expect(detectDesktop('Macintosh; Intel Mac OS X', 0)).toBe('mac')
  expect(detectDesktop('X11; Linux x86_64', 0)).toBe('linux')
  for (const ua of ['Macintosh; Intel Mac OS X','Linux x86_64; Android','iPhone','Linux aarch64','CrOS x86_64','Windows NT 6.0']) {
    expect(detectDesktop(ua, 5)).toBeUndefined()
  }
})

it.each(['download','source'])('sends the shareable %s URL to the recipient’s language and keeps the section anchor',async(section)=>{
  const {NextRequest} = await import('next/server')
  const {proxy} = await import('./proxy')
  for(const lang of languages) {
    const request = new NextRequest('https://stubespiel.ralfboltshauser.com/'+section,{headers:{'accept-language':lang}})
    expect(proxy(request).headers.get('location')).toBe('https://stubespiel.ralfboltshauser.com/'+lang+'#'+section)
  }
})

it.each(languages)('provides the tagged source and Godot steps in %s', lang=>{
  const html=renderToStaticMarkup(<Landing lang={lang}/>)
  const {version}=JSON.parse(readFileSync('../package.json','utf8'))
  expect(html).toContain(copy.source[languages.indexOf(lang)])
  expect(html).toContain('id="source"')
  expect(html).toContain('/archive/refs/tags/v'+version+'.zip')
  expect(html).toContain('https://godotengine.org/download/archive/4.6.2-stable/')
  expect(html).toContain('godot/project.godot')
  expect(html).toContain('F5')
  expect(html).toContain('docs/build-from-source.md#make-a-standalone-app')
})
