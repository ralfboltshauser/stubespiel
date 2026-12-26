import { Landing } from '../../Landing'
export default async function Page({params}: {params: Promise<{lang:string}>}) {
  return <Landing lang={(await params).lang} />
}
