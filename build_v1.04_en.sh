#!/bin/bash
# MemTest em ingles: copia o fonte para uma pasta temporaria, troca os textos (memtest_textos_en.txt) e monta. O fonte e um so.
# Uso: build_v1.04_en.sh ORIGEM.dsk PASTA_DE_SAIDA     (ORIGEM = memtest_v1.04.dsk; gera MEMTEST_v1.04_en.bin e memtest_v1.04_en.dsk/.po)
set -e
O=$(realpath "$1"); D=$(realpath -m "$2"); A=$(cd "$(dirname "$0")" && pwd); T=$(mktemp -d); mkdir -p "$T/src" "$D"
cp "$A"/*.sh "$A"/*.py "$A"/*.txt "$T/src"; cd "$T/src"
python3 traduz_v1.01.py "$A/memtest_v1.04.s" memtest_textos_en.txt memtest_v1.04.s
python3 - <<'PY'
def troca(f, a, b):                      # data no formato dos EUA e o aviso de carga do HELLO
    s = open(f).read(); assert s.count(a) == 1, (f, a); open(f, 'w').write(s.replace(a, b))
troca('build_v1.04.sh', '%d/%m/%Y', '%m/%d/%Y')
troca('monta_disco_v1.04.py', 'CARREGANDO, AGUARDE UNS 15 SEGUNDOS', 'LOADING, PLEASE WAIT 15 SECONDS')
PY
bash build_v1.04.sh
cp ../build/memtest_A.bin "$D/MEMTEST_v1.04_en.bin"
python3 monta_disco_v1.04.py "$O" "$D/MEMTEST_v1.04_en.bin" "$D/memtest_v1.04_en.dsk"
rm -rf "$T"
