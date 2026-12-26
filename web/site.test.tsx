import { expect, it } from 'vitest'
import { renderToStaticMarkup } from 'react-dom/server'
import { readFileSync } from 'node:fs'
import { Landing } from './Landing'
import { languages, joinUrl, language, native } from './config'
import { copy } from './copy'
import catalog from './games.json'

it.each(languages)('pre-renders the %s entry point with both user paths', lang => {
  const i=languages.indexOf(lang)
  const html=renderToStaticMarkup(<Landing lang={lang}/>)
  for (const content of [copy.sofa[i],copy.download[i],copy.join[i],native[i],copy.setup[i]]) expect(html).toContain(content)
  expect(html).toContain('eisstock.webp')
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
