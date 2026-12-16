const fs=require('fs')
let b=fs.readFileSync('before-neck.js','utf8')
const costume=b.match(/await part\('Costume'.*\n/)[0]
b=b.replace(costume,'').replace("await part('Head'",costume+"await part('Head'").replace('343,49,377,615','343,77,377,615').replace('492,271,228,390','492,299,228,390').replace('413,243,307,89','413,271,307,89')
fs.writeFileSync('build.js',b)
fs.writeFileSync('board.js',fs.readFileSync('before-board.js','utf8').replace('top:l.top-5','top:l.top-33'))
