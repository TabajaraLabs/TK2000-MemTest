#!/usr/bin/env python3
"""Monta o disco do MemTest a partir de um disco anterior: troca o MEMTEST e o HELLO (que mostra o aviso de carga).
Uso: monta_disco_v1.04.py ORIGEM.dsk MEMTEST.bin DESTINO.dsk   (gera tambem DESTINO.po, em ordem ProDOS)"""
import sys
VERSAO = 'V1.04'
HOME, PRINT, CHR = 0x97, 0xBA, 0xE7
LINHAS = [(10, [HOME]), (20, [PRINT, '"TK2000 MEMTEST ' + VERSAO + '"']), (30, [PRINT]),
          (40, [PRINT, '"CARREGANDO, AGUARDE UNS 15 SEGUNDOS"']), (50, [PRINT, CHR, '(4);"BRUN MEMTEST"'])]
def basic():
    p, a = b'', 0x0801
    for n, itens in LINHAS:
        c = b''.join(bytes([i]) if isinstance(i, int) else i.encode() for i in itens) + b'\0'
        a += 4 + len(c); p += a.to_bytes(2, 'little') + n.to_bytes(2, 'little') + c
    p += b'\0\0'; return len(p).to_bytes(2, 'little') + p
S = lambda t, s: (t * 16 + s) * 256
def setores(d, nome):
    t, s = d[S(17, 0) + 1], d[S(17, 0) + 2]
    while t:
        for i in range(7):
            e = d[S(t, s) + 11 + 35 * i:][:35]
            if e[0] not in (0, 255) and bytes(c & 127 for c in e[3:33]).decode().strip() == nome:
                r, (a, b) = [], (e[0], e[1])
                while a:
                    o = S(a, b); r += [(d[o + 12 + 2 * k], d[o + 13 + 2 * k]) for k in range(122)]; a, b = d[o + 1], d[o + 2]
                return [x for x in r if x != (0, 0)]
        t, s = d[S(t, s) + 1], d[S(t, s) + 2]
    raise SystemExit('arquivo nao encontrado: ' + nome)
def troca(d, nome, dados):
    l = setores(d, nome); assert len(dados) <= len(l) * 256, nome + ' nao cabe'
    dados = dados.ljust(len(l) * 256, b'\0')
    for i, x in enumerate(l): d[S(*x):S(*x) + 256] = dados[i * 256:i * 256 + 256]
d = bytearray(open(sys.argv[1], 'rb').read()); m = open(sys.argv[2], 'rb').read(); assert len(m) == 10240
troca(d, 'MEMTEST', bytes([0x00, 0x40, 0x00, 0x28]) + m); troca(d, 'HELLO', basic())
open(sys.argv[3], 'wb').write(d)
IL = [0, 14, 13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 15]
open(sys.argv[3][:-4] + '.po', 'wb').write(b''.join(d[S(t, IL[s]):S(t, IL[s]) + 256] for t in range(35) for s in range(16)))
print('ok', len(basic()), 'bytes no HELLO')
