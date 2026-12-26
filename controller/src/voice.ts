/** The microphone: records a few seconds and gives them back turned round, as the TV plays them. */

export const RATE = 16000

/** One channel at 16 kHz, silence cut off, loud enough, last sample first. Free of browser APIs for the tests. */
export function toBackwards(channels: Float32Array[], rate: number): Int16Array {
  const from = channels[0]?.length ?? 0
  const step = rate / RATE
  const mono = new Float32Array(Math.floor(from / step))
  for (let i = 0; i < mono.length; i++) {
    // The mean over each step keeps high notes from folding back.
    const a = Math.floor(i * step)
    const b = Math.max(a + 1, Math.floor((i + 1) * step))
    let sum = 0
    for (const c of channels) for (let k = a; k < b; k++) sum += c[k]
    mono[i] = sum / ((b - a) * channels.length)
  }
  let peak = 0
  for (const v of mono) peak = Math.max(peak, Math.abs(v))
  if (peak < 0.004) return new Int16Array(0) // nobody sang
  const loud = peak * 0.07
  const pad = RATE * 0.12
  let start = mono.findIndex((v) => Math.abs(v) > loud)
  let end = mono.length - 1
  while (end > start && Math.abs(mono[end]) <= loud) end--
  start = Math.max(0, start - pad)
  end = Math.min(mono.length - 1, end + pad)
  const gain = Math.min(0.92 / peak, 40) * 32767
  const out = new Int16Array(end - start + 1)
  const fade = Math.min(400, out.length / 2)
  for (let i = 0; i < out.length; i++) {
    const edge = Math.min(1, i / fade, (out.length - 1 - i) / fade)
    out[i] = mono[end - i] * gain * edge
  }
  return out
}

export type Take = { stop: () => void; done: Promise<Int16Array> }

export const canRecord = () => !!navigator.mediaDevices?.getUserMedia && typeof MediaRecorder !== 'undefined'

/** Must be called from a tap. Rejects when the microphone is refused. */
export async function record(seconds: number, onLevel: (v: number) => void): Promise<Take> {
  const ctx = new AudioContext()
  let stream: MediaStream
  try {
    // Voice filters are made for speech and eat singing.
    stream = await navigator.mediaDevices.getUserMedia({
      audio: { echoCancellation: false, noiseSuppression: false, autoGainControl: true },
    })
  } catch (e) {
    void ctx.close()
    throw e
  }
  void ctx.resume().catch(() => {})
  const ear = ctx.createAnalyser()
  ear.fftSize = 512
  ctx.createMediaStreamSource(stream).connect(ear)
  const wave = new Float32Array(ear.fftSize)
  const meter = setInterval(() => {
    ear.getFloatTimeDomainData(wave)
    onLevel(Math.min(1, Math.sqrt(wave.reduce((n, v) => n + v * v, 0) / wave.length) * 6))
  }, 50)
  const recorder = new MediaRecorder(stream)
  const parts: Blob[] = []
  recorder.ondataavailable = (e) => void (e.data.size && parts.push(e.data))
  const stop = () => {
    if (recorder.state !== 'inactive') recorder.stop()
  }
  const limit = setTimeout(stop, seconds * 1000)
  const done = new Promise<void>((ok, no) => {
    recorder.onstop = () => ok()
    recorder.onerror = () => no(new Error('recording failed'))
  })
    .then(async () => {
      const sound = await ctx.decodeAudioData(await new Blob(parts, { type: recorder.mimeType }).arrayBuffer())
      return toBackwards(Array.from({ length: sound.numberOfChannels }, (_, i) => sound.getChannelData(i)), sound.sampleRate)
    })
    .finally(() => {
      clearTimeout(limit)
      clearInterval(meter)
      stream.getTracks().forEach((t) => t.stop())
      void ctx.close()
    })
  recorder.start()
  return { stop, done }
}
