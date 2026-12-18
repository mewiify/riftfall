// Node 22+. Paints Astra's ivory-and-gold Moonfall icons over the packed chibi sheets.
// Run after Pack.ps1 (it calls this at the end), or alone: `node art/Moonfall/Overlay.cjs`.
// Map.csv says which game key gets which Moonfall picture. Keys not in Map.csv keep their art.
// Sources: 128/<Moonfall>.png are 128px atlas tiles, 256/<Moonfall>.png are masters for the 192px mode tiles.
// Library: Riftfall Vault/05 Art and Audio/Assets/Interface/MoonfallIcons (all 256 icons, Icons.json).
const fs = require('node:fs'), path = require('node:path'), z = require('node:zlib')
const { read } = require('../Hub/png.cjs')

const here = __dirname
const out = path.join(here, '../../src/client/InterfaceArt')
// Must match ORDER in src/client/InterfaceArt/init.luau (128px cells, 4 columns).
const ORDER = ['Gold', 'Gems', 'Cores', 'Modes', 'Units', 'Social', 'Events', 'Campaign',
	'Summon', 'Rewards', 'Settings', 'Attack', 'Auto', 'Speed', 'Lock', 'End', 'Shadow', 'Ring', 'Back']
const MODES = ['Tower', 'BossChallenge', 'DuoTower'] // 192px cells on row y=832 of ChibiExtra

function loadSheet(key, w, h) {
	let parts = [], i = 1
	while (fs.existsSync(path.join(out, key + i + '.luau'))) parts.push(fs.readFileSync(path.join(out, key + i++ + '.luau'), 'utf8').match(/"(.*)"/)[1])
	const data = z.zstdDecompressSync(Buffer.from(parts.join(''), 'base64'))
	if (data.length !== w * h * 4) throw Error(key + ': wrong size')
	return { w, h, data, count: parts.length }
}
function pack(data, level) {
	const packed = z.zstdCompressSync(data, { params: { [z.constants.ZSTD_c_compressionLevel]: level, [z.constants.ZSTD_c_contentSizeFlag]: 1 } })
	if (!z.zstdDecompressSync(packed).equals(data)) throw Error('compression verification failed')
	return packed.toString('base64')
}
function saveSheet(key, sheet) {
	const chunks = pack(sheet.data, 15).match(/.{1,114000}/g)
	for (let i = 1; fs.existsSync(path.join(out, key + i + '.luau')); i++) fs.unlinkSync(path.join(out, key + i + '.luau'))
	chunks.forEach((v, i) => fs.writeFileSync(path.join(out, key + (i + 1) + '.luau'), 'return ' + JSON.stringify(v) + '\n'))
	return chunks.length
}
// Area-average resample in premultiplied alpha, so soft edges stay clean at any size.
function resample(src, size) {
	const dst = Buffer.alloc(size * size * 4), k = src.w / size
	for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
		let a = 0, r = 0, g = 0, b = 0
		const l = x * k, t = y * k
		for (let v = Math.floor(t); v < t + k; v++) for (let u = Math.floor(l); u < l + k; u++) {
			const wt = (Math.min(l + k, u + 1) - Math.max(l, u)) * (Math.min(t + k, v + 1) - Math.max(t, v))
			const j = (v * src.w + u) * 4, al = src.data[j + 3] * wt
			a += al; r += src.data[j] * al; g += src.data[j + 1] * al; b += src.data[j + 2] * al
		}
		const i = (y * size + x) * 4
		if (a > 0) { dst[i] = Math.round(r / a); dst[i + 1] = Math.round(g / a); dst[i + 2] = Math.round(b / a); dst[i + 3] = Math.round(a / (k * k)) }
	}
	return dst
}
function paint(sheet, tile, size, left, top) {
	for (let y = 0; y < size; y++) tile.copy(sheet.data, ((top + y) * sheet.w + left) * 4, y * size * 4, (y + 1) * size * 4)
}

const rows = fs.readFileSync(path.join(here, 'Map.csv'), 'utf8').trim().split(/\r?\n/).slice(1).map(l => l.split(','))
const extraNames = [...fs.readFileSync(path.join(out, 'ChibiIndex.luau'), 'utf8').matchAll(/^\s+"(\w+)",$/gm)].map(m => m[1])
const main = loadSheet('ChibiMain', 512, 640), extra = loadSheet('ChibiExtra', 832, 1024)
let painted = 0
for (const [key, icon, sheet] of rows) {
	if (sheet === 'Main') {
		const n = ORDER.indexOf(key)
		if (n < 0) throw Error('Not a main icon: ' + key)
		paint(main, resample(read(path.join(here, '128', icon + '.png')), 128), 128, n % 4 * 128, Math.floor(n / 4) * 128)
	} else if (sheet === 'Extra') {
		const n = extraNames.indexOf(key)
		if (n < 0) throw Error('Not an extra icon: ' + key)
		paint(extra, resample(read(path.join(here, '128', icon + '.png')), 64), 64, n % 13 * 64, Math.floor(n / 13) * 64)
	} else if (sheet === 'Mode') {
		const tile = resample(read(path.join(here, '256', icon + '.png')), 192)
		const n = MODES.indexOf(key)
		if (n >= 0) paint(extra, tile, 192, n * 192, 832)
		else if (key === 'Expeditions') fs.writeFileSync(path.join(out, 'Expeditions.luau'), 'return ' + JSON.stringify(pack(tile, 19)) + '\n')
		else throw Error('Not a mode tile: ' + key)
	} else throw Error('Unknown sheet ' + sheet)
	painted++
}
const m = saveSheet('ChibiMain', main), e = saveSheet('ChibiExtra', extra)
const index = path.join(out, 'ChibiIndex.luau')
fs.writeFileSync(index, fs.readFileSync(index, 'utf8').replace(/ChibiMain = \d+, ChibiExtra = \d+/, `ChibiMain = ${m}, ChibiExtra = ${e}`))
console.log({ painted, ChibiMain: m, ChibiExtra: e })
