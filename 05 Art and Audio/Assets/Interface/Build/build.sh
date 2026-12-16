#!/bin/bash
# Renders the SVGs, then packs them for the game: PNG to RGBA to zstd to base64 text modules.
# Needs only Windows tools: Edge, PowerShell and the built-in tar.
# Index.luau says how many pieces each picture has, so leftover pieces from a bigger build are ignored.
set -e
cd "$(dirname "$0")/.."
GAME="../../../../Riftfall Game/src/client/InterfaceArt"
mkdir -p "$GAME"
W="$(mktemp -d)"
WW="$(cygpath -m "$W")"
EDGE="/c/Program Files (x86)/Microsoft/Edge/Application/msedge.exe"

pack() { # svg name, key, width, height
  printf '<!doctype html><style>html,body{margin:0;background:transparent;overflow:hidden}svg{display:block}</style>%s' "$(cat "$1.svg")" > "$W/p.html"
  "$EDGE" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=1 --default-background-color=00000000 \
    --user-data-dir="$WW/prof" --window-size="$3,$4" --screenshot="$WW/$2.png" "file:///$WW/p.html" >/dev/null 2>&1
  cp "$W/$2.png" "$1.png"
  powershell.exe -NoProfile -Command "Add-Type -AssemblyName System.Drawing; \$b=New-Object Drawing.Bitmap '$WW/$2.png'; if(\$b.Width -ne $3 -or \$b.Height -ne $4){throw 'size'}; \$d=\$b.LockBits((New-Object Drawing.Rectangle 0,0,$3,$4),'ReadOnly','Format32bppArgb'); \$a=New-Object byte[] ($3*$4*4); [Runtime.InteropServices.Marshal]::Copy(\$d.Scan0,\$a,0,\$a.Length); for(\$i=0;\$i -lt \$a.Length;\$i+=4){\$t=\$a[\$i];\$a[\$i]=\$a[\$i+2];\$a[\$i+2]=\$t}; [IO.File]::WriteAllBytes('$WW/$2.raw',\$a)"
  (cd "$W" && /c/Windows/System32/tar.exe --zstd --options zstd:compression-level=19 --format=raw -cf "$2.zst" "$2.raw")
  # Roblox needs the unpacked size in the zstd header, which tar leaves out. Swap the window byte for it.
  perl -0777 -e 'my ($f,$n)=@ARGV; open F,"<:raw",$f; my $z=<F>; close F; die "header" unless substr($z,0,5) eq "\x28\xb5\x2f\xfd\x04"; substr($z,4,2)=pack("CV",0xA4,$n); open F,">:raw",$f; print F $z' "$W/$2.zst" $(($3 * $4 * 4))
  base64 -w 125000 "$W/$2.zst" | awk -v g="$GAME/$2" 'length($0){n++; printf "return \"%s\"\n",$0 > (g n ".luau")} END{print n}'
}

F=$(pack Rift-glade-battlefield Field 1024 576)
I=$(pack Interface-icons Icons 512 640)
printf 'return { Field = %s, Icons = %s }\n' "$F" "$I" > "$GAME/Index.luau"
cat "$GAME/Index.luau"
ls -la "$GAME"
