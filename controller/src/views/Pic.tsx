/** A face by its id ("kuh"), or the emoji itself. The TV sends both in the same field. */
export const Pic = ({ e }: { e?: string }) =>
  e && /^[a-z_]+$/.test(e) ? <img className="face" src={`/faces/${e}.webp`} alt="" draggable={false} /> : <>{e}</>
