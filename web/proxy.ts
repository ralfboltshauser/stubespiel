import { NextRequest, NextResponse } from 'next/server'
import { language, joinUrl } from './config'
export function proxy(request: NextRequest) {
  const url = request.nextUrl
  const browser = request.headers.get('accept-language')?.split(',').map(s => language(s.trim().split(';')[0])).find(Boolean)
  const lang = language(url.searchParams.get('lang')) || language(request.cookies.get('stube.lang')?.value) || browser || 'de'
  const room = joinUrl(lang, url.searchParams.get('r') ?? '')
  const target = new URL('/' + lang, url)
  if (url.pathname === '/download' || url.pathname === '/source') target.hash = url.pathname.slice(1)
  const response = NextResponse.redirect(room || target)
  response.headers.set('Cache-Control', 'private, no-store')
  return response
}
export const config = { matcher: ['/', '/landing', '/download', '/source'] }
