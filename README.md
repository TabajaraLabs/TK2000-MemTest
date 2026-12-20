# TK2000-MemTest

Teste de RAM para o TK2000 (Microdigital): 64K da base + expansão de 64K/128K. Mostra contador de erros, endereço, região (base ou bloco da expansão), mapa animado de 1K em 1K e bits defeituosos. Vem numa imagem TKDOS 3.3 bootável.

- `memtest_v1.01.dsk` — disco TKDOS que boota direto no teste
- `MEMTEST_v1.01.bin` — o executável (carregar em $4000)
- `memtest_v1.01.s` — fonte comentado (ca65); `build_v1.01.sh` monta; `memtest_v1.01_listagem.lst` — listagem do montador
- `MANUAL_MemTest_v1.01.md` / `.pdf` — manual de uso detalhado

Validado no emulador (https://github.com/TabajaraLabs/tk2000); ainda não testado em hardware real: veja a seção 8 do manual.

## Licença

Conteúdo original sob **CC BY‑NC 4.0**: uso livre, inclusive em outros projetos, **desde que citada a origem (Tabajara Labs)** e **sem fins comerciais**. Detalhes em [`LICENCA.md`](LICENCA.md); texto legal em `LICENSE`. Material de terceiros mantém as licenças originais.
