# TK2000-MemTest

*[English](README_en.md)*

Teste de RAM para o TK2000 (Microdigital): 64K da base + expansão de 64K/128K. Mostra contador de erros, endereço, região (base ou bloco da expansão), mapa animado de 1K em 1K e bits defeituosos. Vem numa imagem TKDOS 3.3 bootável.

- `memtest_v1.04.dsk` e `memtest_v1.04.po` — o mesmo disco TKDOS, que boota direto no teste, nas duas ordens de setores (DOS 3.3 e ProDOS)
- `MEMTEST_v1.04.bin` — o executável (carregar em $4000)
- `memtest_v1.04.s` — fonte comentado (ca65); `build_v1.04.sh` monta; `monta_disco_v1.04.py` gera o disco; `memtest_v1.04_listagem.lst` — listagem do montador
- `MANUAL_MemTest_v1.04.md` / `.pdf` — manual de uso detalhado
- **Versão em inglês:** os arquivos com `_en` no nome (disco, executável e manual). O código é o mesmo: `build_v1.04_en.sh` troca os textos pelos de `memtest_textos_en.txt` e monta. Testada só em simulador.

Testado num TK2000 real de 64K (21/12/2026): passada completa da base sem erros. A parte da expansão de 64K/128K só foi validada no emulador (https://github.com/TabajaraLabs/tk2000): veja a seção 8 do manual.

As versões anteriores ficam em `arquivo/`.

## Novidades

- **v1.04:** aviso "CARREGANDO, AGUARDE UNS 15 SEGUNDOS" enquanto o disco carrega.
- Com interface de disco ligada, não testa mais $C100-$C1FF. A interface responde nessa página mesmo com a RAM selecionada, e a v1.01 mostrava ali um erro falso.
- Tecla **Q** para parar e para reiniciar: o TK2000 não tem ESC.
- Contadores do menu com 6 dígitos, e versão, data e hora da montagem na tela.

## Licença

Conteúdo original sob **CC BY‑NC 4.0**: uso livre, inclusive em outros projetos, **desde que citada a origem (Tabajara Labs)** e **sem fins comerciais**. Detalhes em [`LICENCA.md`](LICENCA.md); texto legal em `LICENSE`. Material de terceiros mantém as licenças originais.
