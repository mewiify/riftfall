# Draws the interface icons as one sheet, 4 across. Run: perl icons.pl > ../Interface-icons.svg
my $blade = "<path d='M22 14 L40 18 L92 76 L78 90 L20 34Z' fill='#e8f0ff'/><path d='M24 18 L84 84 L92 76 L40 18Z' fill='#a9bfe8' stroke='none'/><path d='M70 98 L100 68 L108 76 L96 86 L112 104 L104 112 L86 96 L78 106Z' fill='#f2a21c'/>";
my @i = (
# 0 gold
"<circle cx='64' cy='64' r='48' fill='#f2a21c'/><circle cx='64' cy='60' r='42' fill='#ffd23e' stroke='none'/><circle cx='64' cy='61' r='31' fill='#f2a21c' stroke='none'/><path d='M64 36 L72 54 L90 61 L72 68 L64 86 L56 68 L38 61 L56 54Z' fill='#fff0a0' stroke='#b8660c' stroke-width='4'/><path d='M30 46 Q40 26 60 24' fill='none' stroke='#fff6c8' stroke-width='6'/>",
# 1 gems
"<path d='M36 22 L92 22 L116 52 L64 112 L12 52Z' fill='#e83fb0'/><g stroke='none'><path d='M36 22 L50 52 L12 52Z' fill='#ff9be0'/><path d='M36 22 L92 22 L78 52 L50 52Z' fill='#ffc4ef'/><path d='M92 22 L116 52 L78 52Z' fill='#ff6dcb'/><path d='M50 52 L78 52 L64 112Z' fill='#f65fc2'/><path d='M12 52 L50 52 L64 112Z' fill='#ff7fd3'/></g><path d='M36 22 L92 22 L116 52 L64 112 L12 52Z' fill='none'/>",
# 2 cores
"<path d='M64 10 L104 34 L112 82 L64 118 L16 82 L24 34Z' fill='#284a6e'/><path d='M64 22 L94 40 L100 76 L64 104 L28 76 L34 40Z' fill='#3f78a8' stroke='none'/><path d='M70 28 L46 66 L62 68 L54 102 L86 58 L68 56Z' fill='#7ff4ff' stroke='#d8ffff' stroke-width='3'/>",
# 3 modes
"$blade<g transform='translate(128 0) scale(-1 1)'>$blade</g>",
# 4 units
"<path d='M22 44 Q4 26 12 8 Q32 12 40 32Z M106 44 Q124 26 116 8 Q96 12 88 32Z' fill='#f7e2b0'/><path d='M20 62 Q20 18 64 18 Q108 18 108 62 L102 108 L76 116 L70 84 L58 84 L52 116 L26 108Z' fill='#5f8df0'/><path d='M28 58 Q30 30 58 26 L54 48 Z' fill='#a8c6ff' stroke='none'/><path d='M30 62 L58 70 L54 82 L34 78Z M98 62 L70 70 L74 82 L94 78Z' fill='#181033' stroke='none'/><path d='M57 18 L71 18 L68 66 L60 66Z' fill='#ffd23e'/>",
# 5 social
"<path d='M50 18 Q92 16 92 48 Q92 78 54 78 L32 94 L34 74 Q10 68 10 48 Q10 20 50 18Z' fill='#4fc3ff'/><path d='M80 52 Q118 52 118 82 Q118 100 102 106 L104 120 L86 110 Q50 110 48 84 Q50 54 80 52Z' fill='#ffffff'/><g fill='#181033' stroke='none'><circle cx='68' cy='82' r='6'/><circle cx='84' cy='82' r='6'/><circle cx='100' cy='82' r='6'/></g>",
# 6 events
"<path d='M26 12 L102 12 L102 112 L64 92 L26 112Z' fill='#ef4358'/><path d='M26 12 L42 12 L42 104 L26 112Z' fill='#ff8390' stroke='none'/><path d='M64 26 L72 46 L94 48 L77 62 L83 83 L64 71 L45 83 L51 62 L34 48 L56 46Z' fill='#ffd83e' stroke-width='5'/><path d='M26 12 L102 12 L102 112 L64 92 L26 112Z' fill='none'/>",
# 7 campaign
"<path d='M10 44 L44 32 L84 46 L118 34 L118 100 L84 112 L44 98 L10 110Z' fill='#f7dfa4'/><path d='M44 32 L84 46 L84 112 L44 98Z' fill='#dfb870' stroke='none'/><path d='M22 92 Q40 70 56 84 T102 78' fill='none' stroke='#b4662e' stroke-width='6' stroke-dasharray='9 10'/><path d='M66 80 L66 10' stroke-width='10'/><path d='M69 10 L112 24 L69 44Z' fill='#ef4358'/>",
# 8 summon
"<ellipse cx='64' cy='60' rx='46' ry='52' fill='#6a2bd0'/><ellipse cx='64' cy='60' rx='34' ry='40' fill='#b34dff' stroke='none'/><ellipse cx='64' cy='60' rx='21' ry='28' fill='#f19bff' stroke='none'/><path d='M66 32 L54 58 L66 60 L58 88 L80 54 L67 52Z' fill='#ffffff' stroke='none'/><path d='M12 98 L34 92 L94 92 L116 98 L106 120 L22 120Z' fill='#7c7aa8'/><path d='M26 103 L102 103' stroke='#b9b7e0' stroke-width='5'/>",
# 9 rewards
"<path d='M14 54 Q14 24 42 24 L86 24 Q114 24 114 54 L114 106 L14 106Z' fill='#b5622c'/><path d='M22 50 Q24 32 42 32 L86 32 Q104 32 106 50Z' fill='#e08a44' stroke='none'/><path d='M14 54 L114 54 L114 66 L14 66Z' fill='#ffd23e'/><path d='M28 27 L40 24 L40 106 L28 106Z M88 24 L100 27 L100 106 L88 106Z' fill='#ffd23e' stroke-width='5'/><path d='M50 50 L78 50 L78 74 L64 86 L50 74Z' fill='#fff0a0'/><circle cx='64' cy='64' r='5' fill='#181033' stroke='none'/>",
# 10 settings
"<path d='M54 10 L74 10 L78 26 L91 32 L106 24 L118 40 L108 53 L110 66 L122 78 L112 96 L96 92 L85 101 L82 117 L60 119 L54 104 L41 99 L26 106 L13 90 L22 77 L20 63 L8 52 L18 34 L34 37 L46 28Z' fill='#b9c3e6'/><path d='M30 58 Q36 38 58 34' fill='none' stroke='#ffffff' stroke-width='7'/><circle cx='65' cy='65' r='20' fill='#4a3f86'/>",
# 11 attack
"<path d='M116 10 L112 38 L58 88 L40 70 L88 14Z' fill='#f4f8ff'/><path d='M114 14 L112 38 L58 88 L49 79Z' fill='#a9bfe8' stroke='none'/><path d='M24 66 L34 56 L72 94 L62 104 L48 94 L26 116 L12 102 L34 80Z' fill='#ffc42e'/>",
# 12 auto
"<path d='M100 46 A42 42 0 0 0 28 42 L18 32 L14 66 L48 62 L38 52 A28 28 0 0 1 84 56Z' fill='#ffffff'/><path d='M28 82 A42 42 0 0 0 100 86 L110 96 L114 62 L80 66 L90 76 A28 28 0 0 1 44 72Z' fill='#8ff06a'/>",
# 13 speed
"<path d='M14 22 L34 22 L70 64 L34 106 L14 106 L42 64Z' fill='#ffd23e'/><path d='M58 22 L78 22 L114 64 L78 106 L58 106 L86 64Z' fill='#ffffff'/>",
# 14 lock
"<path d='M38 58 L38 40 Q38 14 64 14 Q90 14 90 40 L90 58 L76 58 L76 42 Q76 28 64 28 Q52 28 52 42 L52 58Z' fill='#cfd6f2'/><rect x='24' y='54' width='80' height='60' rx='12' fill='#8c86c4'/><path d='M34 65 L94 65' stroke='#bdb8ea' stroke-width='6'/><path d='M64 74 a9 9 0 0 1 5 16 L72 102 L56 102 L59 90 a9 9 0 0 1 5 -16Z' fill='#181033' stroke='none'/>",
# 15 end battle
"<path d='M26 12 L38 12 L38 118 L26 118Z' fill='#c98a4a'/><path d='M38 18 Q62 4 82 18 T114 18 L106 46 L114 74 Q96 84 76 72 T38 74Z' fill='#ffffff'/><path d='M38 44 Q60 32 78 44 L78 72 Q60 64 38 74Z M78 16 Q96 26 114 18 L106 46 L78 44Z' fill='#4a3f86' stroke='none'/><path d='M38 18 Q62 4 82 18 T114 18 L106 46 L114 74 Q96 84 76 72 T38 74Z' fill='none'/>",
# 16 ground shadow, 17 turn ring (both stretched into ovals)
"<circle cx='64' cy='64' r='62' fill='url(#sh)' stroke='none'/>",
"<circle cx='64' cy='64' r='56' fill='#ffe25c' fill-opacity='.32' stroke='#ffe25c' stroke-width='8'/><circle cx='64' cy='64' r='40' fill='none' stroke='#fff6c0' stroke-width='4' stroke-opacity='.8'/>",
);
print "<svg xmlns='http://www.w3.org/2000/svg' width='512' height='640' viewBox='0 0 560 700'><defs><radialGradient id='sh'><stop offset='0' stop-color='#071d26' stop-opacity='.75'/><stop offset='.7' stop-color='#071d26' stop-opacity='.5'/><stop offset='1' stop-color='#071d26' stop-opacity='0'/></radialGradient></defs>";
for my $n (0..$#i) {
	printf "<g transform='translate(%d %d)' stroke='#150d2b' stroke-width='7' stroke-linejoin='round' stroke-linecap='round'>%s</g>", ($n%4)*140+6, int($n/4)*140+6, $i[$n];
}
print "</svg>";
