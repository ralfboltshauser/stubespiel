'use client'

import { useEffect, useState } from 'react'
import { Accordion, AccordionHeader, AccordionItem, AccordionPanel, AccordionTrigger } from '@ui-sdk/react/accordion'
import { Dialog, DialogBackdrop, DialogClose, DialogContent, DialogDescription, DialogTitle, DialogTrigger } from '@ui-sdk/react/dialog'
import { Button } from '@ui-sdk/react/button'
import { Input } from '@ui-sdk/react/input'
import { ArrowRight, ArrowUpRight, Check, Share2, ChevronDown, Download, Globe2, Monitor, QrCode, Smartphone, UsersRound, X } from 'lucide-react'
import { copy } from './copy'
import { detectDesktop, type Desktop, downloadBase, packages, site, languages, native, repo, joinUrl } from './config'
import games from './games.json'

const priority = ['eisstock', 'gratwanderung', 'schoggi', 'tschutte', 'hoeher_tiefer', 'schlitteln']
const sorted = [...priority.map(id => games.find(g => g.id === id)!), ...games.filter(g => !priority.includes(g.id))]
const topics = ['phones','tilt','first'] as const
const steps = [['setup', Monitor], ['scan', QrCode], ['choose', Smartphone]] as const

function Landscape() {
  return <svg className="hills" aria-hidden="true" viewBox="0 0 1500 290" preserveAspectRatio="none">
    <defs>
      <path id="pine" d="M0 0L-16 32L-10 31L-23 57L-16 55L-30 85L-4 82V92H4V82L30 85L16 55L23 57L10 31L16 32Z"/>
    </defs>
    <path fill="#82b8de" opacity=".24" d="M0 109L109 52L275 138L374 117L568 181L779 66L857 102L1008 34L1250 125L1430 8L1500 55V290H0Z"/>
    <path fill="#a7d1e9" opacity=".32" d="M0 119L109 52L172 85L115 68L104 85L91 76ZM1330 73L1430 8L1500 55L1432 30L1400 52L1410 36Z"/>
    {[0,1].map(layer => <g key={layer} fill={layer ? '#183962' : '#27568a'}>{Array.from({length:60},(_,i) => {
      const x=i*26, s=.46+.37*Math.sin(i*46+layer*12)+.23*Math.sin(i*22)
      return <use key={i} href="#pine" transform={'translate('+x+' '+Math.round(157+layer*40+32*Math.sin(x/132)-s*58)+') scale('+s.toFixed(2)+')'}/>
    })}</g>)}
    <path fill="#183962" d="M0 176Q238 232 438 184T875 192T1345 178L1500 175V290H0Z"/>
    <path fill="#c2dbef" d="M0 200Q271 265 683 227T1500 176V290H0Z"/>
    <path fill="#f5f9ff" d="M0 195C384 206 540 283 949 234S1335 194 1500 204V290H0Z"/>
  </svg>
}

function Downloads({lang}:{lang:string}) {
  const t = (key:keyof typeof copy) => copy[key][languages.indexOf(lang)]
  const [desktop, setDesktop] = useState<Desktop>()
  const [feedback, setFeedback] = useState<'copied'|'manual'>()
  const link = site+'/download'
  useEffect(() => setDesktop(detectDesktop(navigator.userAgent, navigator.maxTouchPoints)), [])
  async function share() {
    setFeedback(undefined)
    if (navigator.share) {
      try {
        await navigator.share({title:'Stubespiel',url:link})
        return
      } catch (e) {
        if (e instanceof Error && e.name === 'AbortError') return
      }
    }
    try {
      await navigator.clipboard.writeText(link)
      setFeedback('copied')
    } catch {
      setFeedback('manual')
    }
  }
  return <section id="download" className="wrap" aria-labelledby="download-title">
    <h2 id="download-title">{t('getTitle')}</h2>
    <p>{t('getText')}</p>
    <button className="share" onClick={share}>
      {feedback==='copied'?<Check size={19}/>:<Share2 size={19}/>}
      <span aria-live="polite">{t(feedback==='copied'?'copied':'share')}</span>
    </button>
    {feedback==='manual'&&<input readOnly aria-label={t('share')} onFocus={e=>e.target.select()} value={link}/>}
    <div className="packages">
      {packages.map(({os, name, detail, file})=>{
        const warning = os==='mac' ? t('macWarning') : os==='windows' ? t('windowsWarning') : ''
        return <article key={os} data-match={desktop===os}>
          <div className="system"><h3>{name}</h3>{desktop===os&&<span><Check size={16}/>{t('match')}</span>}</div>
          <small>{detail}</small>
          <a className="action" href={downloadBase+file} aria-describedby={os+'-instructions'}><Download/>{t('download')}<span className="sr-only"> {name}</span></a>
          <div id={os+'-instructions'}><p>{t(os)}</p>{warning&&<small>{warning}</small>}</div>
        </article>
      })}
    </div>
  </section>
}

export function Landing({lang}:{lang:string}) {
  const i = languages.indexOf(lang)
  const t = (key:keyof typeof copy) => copy[key][i]
  const [code,setCode] = useState('')
  const [group,setGroup] = useState(0)
  const [category,change] = useState('all')
  const [more,expand] = useState(false)
  const target = joinUrl(lang,code)
  const matching = sorted.filter(g => (!group || group>=g.min) && (category==='all' || (category==='moving') === (g.kind==='sport')))
  const join = <Dialog>
    <DialogTrigger className="action join"><Smartphone/>{t('join')}</DialogTrigger>
    <DialogBackdrop className="veil" />
    <DialogContent className="modal">
      <DialogClose className="close" aria-label={t('close')}><X/></DialogClose>
      <QrCode size={42}/>
      <DialogTitle>{t('join')}</DialogTitle>
      <DialogDescription>{t('tip')}</DialogDescription>
      <form onSubmit={e=>{e.preventDefault(); if(target) location.assign(target)}}>
        <label>{t('code')}
          <Input autoComplete="off" autoCapitalize="characters" spellCheck={false} enterKeyHint="go" placeholder="ABCD"
                 value={code} onChange={e=>setCode(e.target.value.toUpperCase().replace(/[^A-Z]/g,'').slice(0,4))}/>
        </label>
        <Button type="submit" className="action" disabled={!target}>{t('enter')}<ArrowRight/></Button>
      </form>
    </DialogContent>
  </Dialog>
  const getGame = <a className="action get" href="#download"><Download/>{t('download')}</a>
  return <>
    <main>
      <section className="sky">
        <Landscape/>
        <header className="wrap">
          <a href={'/'+lang} className="brand"><img src="/icon.svg" width="46" height="46" alt="" />Stubespiel</a>
          <nav><a href="#games">{t('browse')}</a><a href="#setup">{t('how')}</a></nav>
          <label className="locale">
            <Globe2 size={19}/><span>{native[i]}</span><b>{lang.toUpperCase()}</b><ChevronDown size={16}/>
            <select aria-label={t('language')} value={lang} onChange={e=>{
              const next=e.target.value
              document.cookie='stube.lang='+next+'; Max-Age=31536000; Path=/; SameSite=Lax'
              location.assign('/'+next+location.hash)
            }}>{languages.map((l,j)=><option key={l} lang={l} value={l}>{native[j]}</option>)}</select>
          </label>
        </header>
        <div className="hero wrap">
          <div className="pitch">
            <h1>{t('sofa')}<br/><em>{t('games')}</em></h1>
            <p>{t('intro')}</p>
            <div className="actions">{getGame}{join}</div>
            <small>{t('cost')} · <span>Windows, macOS, Linux</span></small>
          </div>
          <img src="/sled.webp" width={1344} height={1120} className="scene" alt="" fetchPriority="high" />
        </div>
      </section>
      <section className="wrap collection" id="games">
        <h2>{t('picks')}</h2>
        <div className="filters">
          <div>{(['all','moving','sitting'] as const).map(key=>
            <Button className="chip" key={key} aria-pressed={category===key} onClick={()=>{change(key);expand(false)}}>{t(key)}</Button>
          )}</div>
          <label className="count"><UsersRound size={20}/>
            <select aria-label={t('group')} value={group} onChange={e=>{setGroup(Number(e.target.value));expand(false)}}>
              <option value={0}>{t('groupAny')}</option>
              {Array.from({length:10},(_,j)=><option key={j} value={j+1}>{j+1} {t(j===0?'justOne':'players')}</option>)}
            </select>
          </label>
        </div>
        {!matching.length&&<p role="status">{t('none')}</p>}
        <ul className="library" id="library">
          {matching.slice(0,more?games.length:6).map(game=><li key={game.id} className={game.photo?'feature':'cover'}>
            <div className="image">
              <img src={game.photo?'/'+game.id+'.webp':'/covers/'+game.id+'.jpg'} alt="" loading="lazy"/>
              <span><UsersRound size={16}/>{game.min}–10</span>
            </div>
            <div><h3>{game.title[i]}</h3><p>{game.desc[i]}</p></div>
          </li>)}
        </ul>
        {matching.length>6 && <Button className="more" aria-controls="library" aria-expanded={more} onClick={()=>{
          if(more) document.getElementById('games')?.scrollIntoView()
          expand(!more)
        }}>{more?t('less'):t('more')+' ('+matching.length+')'} <ChevronDown/></Button>}
      </section>
      <section id="setup">
        <div className="wrap">
          <h2>{t('how')}</h2>
          <ol>{steps.map(([key,Icon],index)=><li key={key}>
            <div><Icon size={38} /><span>{index+1}</span></div>
            <h3>{t(key)}</h3><p>{t(key+'Text' as 'setupText'|'scanText'|'chooseText')}</p>
          </li>)}</ol>
          <div className="actions">{getGame}{join}</div>
        </div>
      </section>
      <Downloads lang={lang}/>
      <section className="questions wrap">
        <h2>{t('help')}</h2>
        <Accordion>{topics.map(key=><AccordionItem key={key} value={key}>
          <AccordionHeader><AccordionTrigger className="question">{t(key)}<ChevronDown/></AccordionTrigger></AccordionHeader>
          <AccordionPanel><p>{t(key+'Text' as 'phonesText'|'tiltText'|'firstText')}</p></AccordionPanel>
        </AccordionItem>)}</Accordion>
      </section>
    </main>
    <footer className="wrap"><strong>Stubespiel</strong><a href={repo}>GitHub <ArrowUpRight size={16}/></a><a href={repo+'/blob/main/CREDITS.md'}>{t('credits')}</a></footer>
  </>
}
