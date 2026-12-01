#!/bin/sh
# Publicar una version nueva de un tiron (desde la raiz del repositorio):
#   sh tools/publicar.sh x.y.z "texto en ingles" "texto en espanol" [ficheros...]
# 1. Pasa las pruebas normales y la de estres a la vez (en paralelo).
# 2. Sube la version (tools/nueva_version.lua), hace el commit y el push a main.
# 3. Espera a que GitHub publique en CurseForge y dice como ha ido (sin esperas fijas: mira cada 10 s).
# Sin ficheros, el commit lleva todo lo cambiado (git add -A); con ficheros, solo esos (mas Data.lua, el toc y el CHANGELOG).
set -e
ver="$1"; en="$2"; es="$3"
[ -n "$ver" ] && [ -n "$en" ] && [ -n "$es" ] || { echo "uso: sh tools/publicar.sh x.y.z \"ingles\" \"espanol\" [ficheros...]"; exit 1; }
shift 3
root=$(pwd)

echo "Pruebas (normal y estres a la vez)..."
cd "$root/tests"
texlua run.lua .. > /tmp/pub_normal.txt 2>&1 & p1=$!
SLICE_STRESS=1 texlua run.lua .. > /tmp/pub_estres.txt 2>&1 & p2=$!
r1=0; r2=0
wait $p1 || r1=$?
wait $p2 || r2=$?
cd "$root"
tail -1 /tmp/pub_normal.txt; tail -1 /tmp/pub_estres.txt
if [ $r1 -ne 0 ] || [ $r2 -ne 0 ] || ! tail -1 /tmp/pub_normal.txt | grep -q " 0 fallos" || ! tail -1 /tmp/pub_estres.txt | grep -q " 0 fallos"; then
  grep -a "FAIL\|^ERROR" /tmp/pub_normal.txt /tmp/pub_estres.txt | head -20
  echo "Las pruebas fallan: no publico."; exit 1
fi

texlua tools/nueva_version.lua "$ver" "$en" "$es"
if [ $# -gt 0 ]; then git add "$@" Data.lua MascotaGuild.toc CHANGELOG.md; else git add -A; fi
msg="$ver: $es"
[ -n "$COMMIT_MSG" ] && msg="$COMMIT_MSG"
git commit -q -F - <<EOF
$msg

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_012LD8pPP4PDPEaU8sPEfgUB
EOF
sha=$(git rev-parse HEAD)
git push -q origin HEAD:main

# esperar a "Publicar en CurseForge" de este commit y luego a "Empaquetar y subir" (la subida en si)
echo "Esperando a GitHub..."
wait_run() { # $1 = nombre del workflow; $2 = filtro jq extra
  i=0
  while [ $i -lt 60 ]; do
    line=$(gh run list -R Edudino/MascotaGuild -L 10 --json name,status,conclusion,headSha,displayTitle \
      --jq "[.[] | select(.name == \"$1\") $2][0] | \"\(.status) \(.conclusion)\"" 2>/dev/null || true)
    case "$line" in
      "completed success") echo "$1: bien"; return 0 ;;
      completed*) echo "$1: $line"; return 1 ;;
    esac
    sleep 10; i=$((i + 1))
  done
  echo "$1: sigue sin acabar"; return 1
}
wait_run "Publicar en CurseForge" "| select(.headSha == \"$sha\")"
wait_run "Empaquetar y subir" "| select(.displayTitle == \"v$ver\" or .headSha == \"$sha\")"
echo "Publicada la $ver."
