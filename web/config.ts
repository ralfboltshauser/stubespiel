export const site = 'https://stubespiel.ralfboltshauser.com'
export const controller = 'https://stubespiel.vercel.app/'
export const repo = 'https://github.com/ralfboltshauser/stubespiel'
export const download = repo + '/releases/latest/download/Stubespiel-macOS.zip'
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
