# Draws the Rift glade battlefield as an SVG. Run: perl battlefield.pl > ../Rift-glade-battlefield.svg
srand(7);
my $s = "";
sub tuft { my ($x,$y,$k,$c)=@_; "<path d='M".($x-12*$k)." $y q".(-4*$k)." ".(-14*$k)." ".(-10*$k)." ".(-20*$k)." q".(14*$k)." ".(6*$k)." ".(16*$k)." ".(16*$k)." q".(2*$k)." ".(-18*$k)." ".(7*$k)." ".(-28*$k)." q".(8*$k)." ".(14*$k)." ".(7*$k)." ".(28*$k)." q".(6*$k)." ".(-10*$k)." ".(17*$k)." ".(-14*$k)." q".(-9*$k)." ".(8*$k)." ".(-10*$k)." ".(18*$k)." z' fill='$c'/>" }
sub shroom { my ($x,$y,$k,$cap)=@_; "<g transform='translate($x $y) scale($k)' stroke='#3a2036' stroke-width='5' stroke-linejoin='round'><path d='M-9 0 Q-5 -24 -8 -42 L9 -42 Q6 -22 12 0 Z' fill='#f6dcb8'/><path d='M-36 -38 Q-34 -80 0 -82 Q36 -80 38 -38 Q0 -26 -36 -38Z' fill='$cap'/><path d='M-22 -54 Q-18 -68 -5 -71' fill='none' stroke='#ffe0b0' stroke-opacity='.55'/></g>" }
sub crystal { my ($x,$y,$k)=@_; "<ellipse cx='$x' cy='$y' rx='".(58*$k)."' ry='".(17*$k)."' fill='#c65cff' opacity='.28'/><g transform='translate($x $y) scale($k)' stroke='#231240' stroke-width='4' stroke-linejoin='round'><path d='M-30 2 L-38 -30 L-25 -48 L-10 -26 L-8 4Z' fill='#8d43d8'/><path d='M-14 5 L-18 -54 L2 -86 L20 -50 L14 6Z' fill='#b868ff'/><path d='M-14 5 L-18 -54 L2 -86 L0 6Z' fill='#e2b0ff' stroke='none'/><path d='M12 5 L18 -28 L32 -40 L38 -20 L28 5Z' fill='#9a4ce8'/></g>" }
sub rock { my ($x,$y,$k)=@_; "<g transform='translate($x $y) scale($k)' stroke='#14303a' stroke-width='4' stroke-linejoin='round'><path d='M-40 4 L-34 -20 L-8 -32 L22 -26 L40 0 L30 8 L-30 9Z' fill='#4b6f74'/><path d='M-34 -20 L-8 -32 L22 -26 L4 -14Z' fill='#7fa39d' stroke='none'/></g>" }
sub bigshroom { my ($x,$y,$k,$c,$c2)=@_; "<g transform='translate($x $y) scale($k)'><path d='M-18 0 Q-6 -90 -14 -190 L18 -190 Q8 -80 26 0Z' fill='$c'/><path d='M-120 -180 Q-100 -275 5 -280 Q112 -274 125 -180 Q0 -145 -120 -180Z' fill='$c'/><path d='M-120 -180 Q0 -205 125 -180 Q0 -145 -120 -180Z' fill='$c2'/></g>" }

$s .= "<svg xmlns='http://www.w3.org/2000/svg' width='1024' height='576' viewBox='0 0 1600 900'><defs>
<linearGradient id='sky' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='#171238'/><stop offset='.55' stop-color='#3a2a78'/><stop offset='1' stop-color='#8a4fae'/></linearGradient>
<linearGradient id='gr' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='#4b9a86'/><stop offset='.35' stop-color='#33796f'/><stop offset='1' stop-color='#1b4650'/></linearGradient>
<radialGradient id='glow'><stop offset='0' stop-color='#ff9bf0' stop-opacity='.95'/><stop offset='.4' stop-color='#d25cff' stop-opacity='.45'/><stop offset='1' stop-color='#9a3cff' stop-opacity='0'/></radialGradient>
<linearGradient id='vg' x1='0' y1='0' x2='0' y2='1'><stop offset='0' stop-color='#0d0a22' stop-opacity='0'/><stop offset='1' stop-color='#0d0a22' stop-opacity='.62'/></linearGradient></defs>
<rect width='1600' height='320' fill='url(#sky)'/>";
for (1..60) { my ($x,$y,$r)=(int rand 1600,int rand 200,1+rand 1.8); $s .= sprintf "<circle cx='%d' cy='%d' r='%.1f' fill='#fff' opacity='%.2f'/>",$x,$y,$r,.3+rand .6 }
$s .= "<path d='M0 150 Q160 120 330 148 Q460 168 610 146 L610 168 Q440 196 300 174 Q150 156 0 182Z' fill='#6a43a6' opacity='.5'/><path d='M1600 110 Q1450 88 1300 112 Q1190 128 1060 110 L1060 128 Q1200 156 1330 138 Q1460 118 1600 142Z' fill='#6a43a6' opacity='.5'/>";
# the rift
$s .= "<ellipse cx='815' cy='130' rx='360' ry='200' fill='url(#glow)'/><path d='M770 -10 L806 52 L776 84 L822 128 L792 168 L826 214 L812 290 L846 222 L822 176 L858 132 L818 92 L846 46 L818 -10Z' fill='#f08cff' stroke='#8f2ee0' stroke-width='7' stroke-linejoin='round'/><path d='M786 -10 L820 50 L794 84 L838 130 L806 170 L832 214 L818 262 L836 212 L814 172 L846 130 L806 88 L832 48 L804 -10Z' fill='#fff3ff'/>";
# floating islands
$s .= "<g fill='#6a4cb4' stroke='#231750' stroke-width='5' stroke-linejoin='round'><path d='M520 198 L640 192 L622 222 L592 250 L570 232 L544 226Z'/><path d='M1010 190 L1120 186 L1100 218 L1066 244 L1044 218Z'/><path d='M660 152 L706 150 L692 174 L676 182Z'/><path d='M930 160 L980 158 L962 186 L946 182Z'/></g><path d='M520 198 Q580 178 640 192 L634 204 Q580 196 528 208Z M1010 190 Q1066 172 1120 186 L1112 198 Q1066 188 1018 202Z' fill='#63b08f'/>";
# far hills and giant mushrooms
$s .= "<path d='M0 250 L90 190 L170 232 L270 168 L380 236 L470 204 L580 252 L690 226 L800 256 L920 222 L1030 250 L1130 196 L1230 240 L1330 176 L1440 234 L1530 196 L1600 226 L1600 320 L0 320Z' fill='#4b3590'/><path d='M0 270 Q150 222 320 262 T700 264 T1080 262 T1600 252 L1600 330 L0 330Z' fill='#33427f'/>";
$s .= bigshroom(60,310,.95,'#2b3a70','#3d5490').bigshroom(200,300,.55,'#34477f','#4a619a').bigshroom(1545,310,1.0,'#2b3a70','#3d5490').bigshroom(1385,300,.62,'#34477f','#4a619a').bigshroom(335,296,.34,'#3c5189','#5069a2').bigshroom(1262,296,.38,'#3c5189','#5069a2');
# ground
$s .= "<path d='M0 284 Q220 254 470 274 T900 272 T1300 270 T1600 280 L1600 900 L0 900Z' fill='url(#gr)'/><path d='M0 284 Q220 254 470 274 T900 272 T1300 270 T1600 280' fill='none' stroke='#8fdcb4' stroke-width='5' opacity='.55'/>";
$s .= "<path d='M520 900 Q640 640 730 480 Q780 370 792 276 L838 276 Q850 380 900 490 Q990 660 1120 900Z' fill='#5fae8c' opacity='.28'/><path d='M640 900 Q730 640 776 480 Q800 380 806 276 L826 276 Q834 390 856 490 Q900 660 1000 900Z' fill='#8fd0a0' opacity='.2'/>";
$s .= "<ellipse cx='440' cy='505' rx='380' ry='165' fill='#63b48f' opacity='.30'/><ellipse cx='1170' cy='505' rx='380' ry='165' fill='#63b48f' opacity='.30'/><ellipse cx='440' cy='520' rx='300' ry='122' fill='#8ad0a0' opacity='.17'/><ellipse cx='1170' cy='520' rx='300' ry='122' fill='#8ad0a0' opacity='.17'/>";
$s .= "<g fill='none' stroke='#153f48' stroke-width='6' stroke-linecap='round' opacity='.5'><path d='M-10 420 Q110 350 250 352'/><path d='M1610 410 Q1500 346 1370 350'/><path d='M60 740 Q240 650 470 700'/><path d='M1560 730 Q1360 650 1150 696'/><path d='M690 800 Q800 760 930 806'/></g>";
for (1..46) { my $x=int rand 1600; my $y=310+int rand 560; next if ($x>240&&$x<700||$x>900&&$x<1370)&&$y>370&&$y<650; my $k=.45+($y-300)/900; $s .= tuft($x,$y,$k,(rand)>.5?'#235f5c':'#58ab86') }
$s .= rock(86,372,.8).rock(1508,392,.9).rock(770,640,.55).rock(1290,742,.9).rock(330,770,.8).rock(860,352,.35);
$s .= crystal(170,470,.8).crystal(1452,512,.85).crystal(96,700,1.05).crystal(1520,742,1.0).crystal(742,352,.36).crystal(912,396,.42);
my ($r,$o,$y)=('#ea7444','#f0894a','#f0a04a');
$s .= shroom(268,352,.42,$o).shroom(298,360,.3,$o).shroom(1330,360,.42,$o).shroom(52,560,.75,$r).shroom(100,576,.5,$y).shroom(1560,600,.78,$r).shroom(1508,612,.48,$y).shroom(700,712,.6,$r).shroom(745,722,.4,$y).shroom(960,768,.55,$r);
for (1..26) { my ($x,$y,$r)=(int rand 1600,300+int rand 420,2+rand 3.5); $s .= sprintf "<circle cx='%d' cy='%d' r='%.1f' fill='#ffd8ff' opacity='.12'/><circle cx='%d' cy='%d' r='%.1f' fill='#ffe9ff' opacity='.75'/>",$x,$y,$r*3,$x,$y,$r }
$s .= "<rect y='560' width='1600' height='340' fill='url(#vg)'/></svg>";
print $s;
