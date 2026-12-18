# Run under PowerShell 7 with Node 24. Rebuilds only the chibi atlases.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Set-Location -LiteralPath $PSScriptRoot
$rows=Import-Csv ./IconIndex.csv
$out=Join-Path $PSScriptRoot '../src/client/InterfaceArt'
$large=[Drawing.Bitmap]::FromFile("$PSScriptRoot/Interface-icons.png")
# The selected navigation style replaces seven hub cells and uses the first
# unused cell after Shadow and Ring for Back. Keep the original art intact.
$nav=[Drawing.Graphics]::FromImage($large)
$nav.CompositingMode=[Drawing.Drawing2D.CompositingMode]::SourceCopy
try {
 $keys=@{Modes=3;Units=4;Social=5;Events=6;Campaign=7;Summon=8;Rewards=9;Back=18}
 foreach($key in $keys.Keys){
  $cell=$keys[$key]
  $tile=[Drawing.Bitmap]::FromFile("$PSScriptRoot/Navigation/$key.png")
  try {
   if ($tile.Width -ne 128 -or $tile.Height -ne 128){throw "Wrong tile size for $key"}
   $bounds=[Drawing.Rectangle]::new([int](($cell%4)*128),[int]([Math]::Floor($cell/4)*128),128,128)
   $nav.DrawImage($tile,$bounds,0,0,128,128,[Drawing.GraphicsUnit]::Pixel)
  }finally{$tile.Dispose()}
 }
}finally{$nav.Dispose()}
$extra=[Drawing.Bitmap]::new(832,1024)
$gr=[Drawing.Graphics]::FromImage($extra)
$gr.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$gr.PixelOffsetMode=[Drawing.Drawing2D.PixelOffsetMode]::Half
$pages=@{}
$names=@()
$modes=@('Tower','BossChallenge','DuoTower')
for($i=0;$i -lt $modes.Count;$i++){
 $source=[Drawing.Bitmap]::FromFile("$PSScriptRoot/Sheets/$($modes[$i]).png")
 $gr.DrawImage($source,[Drawing.Rectangle]::new($i*192,832,192,192),0,0,$source.Width,$source.Height,[Drawing.GraphicsUnit]::Pixel)
 $source.Dispose()
}
foreach($r in $rows){
 if($r.AtlasCell -ne '' -or $r.Icon -in $modes){continue}
 if(!$pages.ContainsKey($r.Page)){$pages[$r.Page]=[Drawing.Bitmap]::FromFile("$PSScriptRoot/Sheets/$($r.Page)")}
 $n=$names.Count
 $bounds=[Drawing.Rectangle]::new(($n%13)*64,[Math]::Floor($n/13)*64,64,64)
 $gr.DrawImage($pages[$r.Page],$bounds,[int]$r.Left,[int]$r.Top,128,128,[Drawing.GraphicsUnit]::Pixel)
 $names+=$r.Icon
}
if($names.Count -ne 166){throw 'Unexpected chibi layout'}
$gr.Dispose()
foreach($img in $pages.Values){$img.Dispose()}
function Write-PackedSheet($img,$key){
 $rect=[Drawing.Rectangle]::new(0,0,$img.Width,$img.Height)
 $lock=$img.LockBits($rect,[Drawing.Imaging.ImageLockMode]::ReadOnly,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
 $data=[byte[]]::new($img.Width*$img.Height*4)
 [Runtime.InteropServices.Marshal]::Copy($lock.Scan0,$data,0,$data.Length)
 $img.UnlockBits($lock)
 $img.Dispose()
 $file=[IO.Path]::GetTempFileName()
 try {
 [IO.File]::WriteAllBytes($file,$data)
 node -e '
 const fs=require("node:fs"),z=require("node:zlib"),[file,key,dir]=process.argv.slice(1)
 const b=fs.readFileSync(file)
 for(let i=0;i<b.length;i+=4){let tmp=b[i];b[i]=b[i+2];b[i+2]=tmp}
 const packed=z.zstdCompressSync(b,{params:{[z.constants.ZSTD_c_compressionLevel]:15,[z.constants.ZSTD_c_contentSizeFlag]:1}})
 if(!z.zstdDecompressSync(packed).equals(b))throw Error("compression verification failed")
 const chunks=packed.toString("base64").match(/.{1,114000}/g)
 chunks.forEach((v,i)=>fs.writeFileSync(dir+"/"+key+(i+1)+".luau","return "+JSON.stringify(v)+"\n"))
 console.log(chunks.length)' $file $key $out
 if($LASTEXITCODE -ne 0){throw 'Packing failed'}
 }finally{Remove-Item -LiteralPath $file}
}
$main=Write-PackedSheet $large 'ChibiMain'
$sub=Write-PackedSheet $extra 'ChibiExtra'
$order="return { ChibiMain = $main, ChibiExtra = $sub, Extra = {"+[Environment]::NewLine
$order+=($names | ForEach-Object { '    "'+$_+'",' }) -join [Environment]::NewLine
$order+=[Environment]::NewLine+'} }'
[IO.File]::WriteAllText("$out/ChibiIndex.luau",$order.Replace([Environment]::NewLine,[string][char]10))

# Paint Astra's Moonfall icons over the chibi cells listed in Moonfall/Map.csv.
node ./Moonfall/Overlay.cjs
if($LASTEXITCODE -ne 0){throw 'Moonfall overlay failed'}
