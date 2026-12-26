import { languages, site } from '../config'
export default function sitemap() {
  return languages.map(l => ({url: site + '/' + l}))
}
