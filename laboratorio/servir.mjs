// Laboratório do Redrix: serve as páginas (laboratorio/<pagina>/) e grava as anotações do painel de
// Refinamento (servidor.cjs). Rodar: node laboratorio/servir.mjs  ->  http://localhost:5190/ponte/
import { createServer } from 'node:http'
import { createRequire } from 'node:module'
import { readFile } from 'node:fs/promises'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const LAB = path.dirname(fileURLToPath(import.meta.url))
const { middleware } = createRequire(import.meta.url)('./servidor.cjs')
const TIPOS = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.svg': 'image/svg+xml', '.png': 'image/png' }
const PORTA = Number(process.env.PORTA ?? 5190)

createServer((req, res) => middleware(req, res, async () => {
  let rota = decodeURIComponent(new URL(req.url, 'http://x').pathname)
  if (rota.endsWith('/')) rota += 'index.html'
  const arq = path.join(LAB, path.normalize(rota))
  if (!arq.startsWith(LAB)) { res.statusCode = 403; return res.end() }
  try {
    const corpo = await readFile(arq)
    res.setHeader('Content-Type', TIPOS[path.extname(arq)] ?? 'application/octet-stream')
    res.setHeader('Cache-Control', 'no-store')
    res.end(corpo)
  } catch { res.statusCode = 404; res.end('não encontrado') }
})).listen(PORTA, '127.0.0.1', () => console.log(`laboratório em http://localhost:${PORTA}/ponte/`))
