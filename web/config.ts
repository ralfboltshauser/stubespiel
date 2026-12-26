export const site = 'https://stubespiel.ralfboltshauser.com'
export const controller = 'https://stubespiel.vercel.app/'
export const repo = 'https://github.com/ralfboltshauser/stubespiel'
export const sourceTag = 'v1.2.0'
export const sourceZip = repo + '/archive/refs/tags/' + sourceTag + '.zip'
export const godotEditor = 'https://godotengine.org/download/archive/4.6.2-stable/'
export const languages = ['de', 'en', 'fr', 'it', 'es']
export const native = ['Deutsch', 'English', 'Français', 'Italiano', 'Español']
export function language(value?: string | null) {
  const base = value?.toLowerCase().split(/[-_]/)[0]
  return base && languages.includes(base) ? base : undefined
}
export function joinUrl(lang: string, value: string) {
  const code = value.trim().toUpperCase()
  if (!/^[A-Z]{4}$/.test(code)) return null
  return controller + '?r=' + code + '&lang=' + (language(lang) ?? 'de')
}

export const packages = [
  {os:'windows', name:'Windows', detail:'x64 · .exe', file:'Stubespiel-Windows-Setup.exe'},
  {os:'mac', name:'macOS', detail:'Apple silicon + Intel · .dmg', file:'Stubespiel-macOS.dmg'},
  {os:'linux', name:'Linux', detail:'x86-64 · .tar.gz', file:'Stubespiel-Linux-x86_64.tar.gz'},
] as const
export type Desktop = (typeof packages)[number]['os']
export const downloadBase = repo + '/releases/latest/download/'
export function detectDesktop(ua: string, touch: number): Desktop | undefined {
  if (/Android|Mobile|iPhone|iPad|iPod|CrOS/i.test(ua)) return
  if (/Macintosh/i.test(ua)) return touch > 1 ? undefined : 'mac'
  if (/Windows/i.test(ua) && /Win64|WOW64|x64/i.test(ua)) return 'windows'
  if (/Linux.*(x86_64|amd64)/i.test(ua)) return 'linux'
}
