import { useSyncExternalStore } from 'react'
import { Connection } from './net/connection'
import type { Profile } from './net/protocol'

/** Pictures in public/faces, the same ids as godot/assets/faces. */
export const AVATARS = [
  'kuh', 'fondue', 'raclette', 'steinbock', 'schoggi',
  'gipfeli', 'samichlaus', 'wichtel', 'skifahrer', 'bergfuehrer',
  'grosi', 'koch', 'punk', 'pirat', 'taucher',
  'geschmolzen', 'verkehrt', 'eule', 'koenigin',
] as const

// Storage can throw (private mode, blocked cookies); the app then still works for one session.
const read = (s: () => Storage, k: string) => {
  try {
    return s().getItem(k)
  } catch {
    return null
  }
}
const write = (s: () => Storage, k: string, v: string) => {
  try {
    s().setItem(k, v)
  } catch {
    /* see above */
  }
}
const local = () => localStorage
const session = () => sessionStorage

function loadPid(): string {
  const old = read(local, 'stube.pid')
  if (old && old.length >= 8 && old.length <= 64) return old
  const pid = Array.from(crypto.getRandomValues(new Uint8Array(12)), (b) => b.toString(16).padStart(2, '0')).join('')
  write(local, 'stube.pid', pid)
  return pid
}

export function loadProfile(): Profile {
  const avatar = read(local, 'stube.avatar')
  return {
    name: read(local, 'stube.name') ?? '',
    avatar: avatar && AVATARS.some((id) => id === avatar) ? avatar : AVATARS[Math.floor(Math.random() * AVATARS.length)],
  }
}

export function saveProfile(p: Profile) {
  write(local, 'stube.name', p.name)
  write(local, 'stube.avatar', p.avatar)
}

/** The table this phone sits at, so a reload goes straight back in. */
export const seatedCode = {
  get: () => read(local, 'stube.code') ?? '',
  set: (code: string) => write(local, 'stube.code', code),
}

/** Half-finished answers survive a page the phone threw away while locked. */
export const draft = {
  get<T>(key: string): T | null {
    try {
      return JSON.parse(read(session, 'stube.draft') ?? 'null')?.[key] ?? null
    } catch {
      return null
    }
  },
  set: (key: string, value: unknown) => write(session, 'stube.draft', JSON.stringify({ [key]: value })),
}

export const connection = new Connection(loadPid())
export const useConnection = () => useSyncExternalStore(connection.subscribe, connection.snapshot)
