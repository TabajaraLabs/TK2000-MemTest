#!/bin/bash
# Gera memtest_A.bin (arquivo final, carregado em $4000) a partir de memtest_v1.03.s
# Uso:  source ../../Ferramentas/env.sh ; ./build_v1.03.sh
set -e
cd "$(dirname "$0")"
SRC=memtest_v1.03.s
OUT=../build
mkdir -p $OUT
mkcfg() {  # $1 = base (hex sem $)
  b=$((16#$1))
  printf 'MEMORY {\n CODE: file=%%O, start=$%04X, size=$1400, fill=yes, fillval=$FF;\n SLOT: file=%%O, start=$%04X, size=$1400, fill=yes, fillval=$FF;\n WS: file="", start=$%04X, size=$0400;\n}\nSEGMENTS {\n CODE: load=CODE, type=ro;\n SLOT: load=SLOT, type=ro, optional=yes;\n BSS: load=WS, type=bss;\n}\n' $b $((b+0x1400)) $((b+0x2800))
}
# data e hora da montagem (aparecem no menu)
printf '.byte "%s"\n' "$(TZ=America/Sao_Paulo date '+%d/%m/%Y %H:%M')" > data.inc
# copia B (ROLE=1, base $6800)
mkcfg 6C00 > $OUT/cfgB.cfg
ca65 --cpu 6502 -D ROLE=1 $SRC -o $OUT/memtest_B.o -l $OUT/memtest_B.lst
ld65 -C $OUT/cfgB.cfg -o $OUT/memtest_B.bin -m $OUT/memtest_B.map $OUT/memtest_B.o
cp $OUT/memtest_B.bin memtest_B.bin
# copia A (ROLE=0, base $4000) com a imagem de B no slot
mkcfg 4000 > $OUT/cfgA.cfg
ca65 --cpu 6502 -D ROLE=0 $SRC -o $OUT/memtest_A.o -l $OUT/memtest_A.lst
ld65 -C $OUT/cfgA.cfg -o $OUT/memtest_A.bin -m $OUT/memtest_A.map $OUT/memtest_A.o
rm -f memtest_B.bin || true
ls -l $OUT/memtest_A.bin $OUT/memtest_B.bin
