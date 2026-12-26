import { Analytics } from '@vercel/analytics/next'
import { notFound } from 'next/navigation'
import localFont from 'next/font/local'
import type { Metadata } from 'next'
import { languages, site } from '../../config'
import { copy } from '../../copy'
import '../style.css'

const heading = localFont({src:'../../public/fonts/Fredoka.woff2', weight:'300 700', variable:'--display'})
const body = localFont({src:'../../public/fonts/Nunito.woff2', weight:'200 1000', variable:'--body'})
export const dynamicParams = false
export const generateStaticParams = () => languages.map(lang => ({lang}))
type Props = { params: Promise<{ lang: string }> }
export async function generateMetadata({ params }: Props): Promise<Metadata> {
  const {lang} = await params
  const i = languages.indexOf(lang)
  if (i < 0) notFound()
  return {
    metadataBase: new URL(site), title: 'Stubespiel · ' + copy.sofa[i] + ' ' + copy.games[i],
    description: copy.intro[i], icons: {icon:'/icon.svg', apple:'/icon-180.png'},
    alternates: {canonical:'/'+lang, languages:Object.fromEntries(languages.map(l => [l,'/'+l]))},
    openGraph: {images: [{url:'/eisstock.webp',width:1920,height:1080}], siteName:'Stubespiel'}
  }
}
export default async function Layout({params,children}: Props & {children: React.ReactNode}) {
  const {lang} = await params
  return <html lang={lang === 'de' ? 'de-CH' : lang} className={heading.variable+' '+body.variable}>
    <body>
      {children}
      <Analytics />
    </body>
  </html>
}
