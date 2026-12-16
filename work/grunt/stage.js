const fs=require('fs')
let file='BattleUI.client.luau',s=fs.readFileSync('before/'+file,'utf8')
function sub(a,b){if(!s.includes(a))throw Error(a);s=s.replace(a,b)}
sub("local Alchemist =", 'local Grunt = require(script.Parent:WaitForChild("GruntArt"))\nlocal Alchemist =')
sub('Alchemist = Alchemist}', 'Alchemist = Alchemist, Grunt = Grunt}')
sub('Alchemist and Guard use sprite art','Alchemist, Grunt and Guard use sprite art')
sub("cards[source].art == Alchemist or ((", "cards[source].art == Alchemist or cards[source].art == Grunt or ((")
sub("cards[source].art == Alchemist then cards[source].art.impact", "cards[source].art == Alchemist or cards[source].art == Grunt then cards[source].art.impact")
fs.writeFileSync(file,s)
