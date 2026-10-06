import {randomBytes} from 'node:crypto'
import {writeFileSync} from 'node:fs'
const hex=()=>randomBytes(32).toString('hex')
writeFileSync(new URL('../.env',import.meta.url),'POSTGRES_PASSWORD='+hex()+'\nCSRF_SECRET='+hex()+'\n',{flag:'wx',mode:0o600})
