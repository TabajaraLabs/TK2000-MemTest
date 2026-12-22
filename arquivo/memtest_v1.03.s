; ============================================================================
;  TK2000 MemTest  v1.01
;  Teste da RAM do Microdigital TK2000 II: 64K "normais" + expansao de 64K/128K
;  (c) 2026 Tabajara Labs  -  https://github.com/TabajaraLabs/TK2000-MemTest
;
;  Montar com ca65 (cc65). Duas copias do motor sao geradas a partir deste
;  mesmo fonte (ROLE=0 -> copia A em $4000, ROLE=1 -> copia B em $6C00); a copia
;  A carrega a imagem da B dentro do proprio arquivo (veja "ESTRATEGIA" abaixo).
;
;  ESTRATEGIA
;  ----------
;  O programa roda da RAM que ele proprio testa. Para testar TODA a RAM, existem
;  duas copias identicas do motor ("A" e "B"), cada uma com 11K:
;     fase 1: a copia A testa tudo, menos os 11K onde ela mesma esta;
;     fase 2: a copia A copia o motor para a regiao B (testada na fase 1) e
;             pula para ela; a copia B testa os 11K da regiao A, depois
;             restaura a copia A e pula de volta.
;  Paginas do sistema (pagina zero, pilha, $0200-$07FF e a tela de texto em
;  $2000-$3FFF) sao testadas sem perder o conteudo: salva, testa, restaura.
; ============================================================================
        .setcpu "6502"

; ---- parametros de montagem -------------------------------------------------
        .ifndef ROLE
ROLE    = 0
        .endif
A_BASE  = $4000                 ; copia A
B_BASE  = $6C00
RANGE   = $2C00
SLOTOFF = $1400
WSOFF   = $2800
CODELEN = $1400
        .if ROLE = 0
ME      = A_BASE
OTHER   = B_BASE
        .else
ME      = B_BASE
OTHER   = A_BASE
        .endif



; ---- ROM do TK2000 ------------------------------------------------------------
COUT    = $FDED
PRBYTE  = $FDDA
KEYPOLL = $F043                 ; teste de tecla sem esperar: C=1 -> A = tecla
HOME    = $FC58
SETVID  = $FE93
SETKBD  = $FE89
RESETV  = $FFFC
CH      = $24
CV      = $25
MAPROM  = $C05A                 ; $C100-$FFFF = ROM
MAPRAM  = $C05B                 ; $C100-$FFFF = RAM
; ---- expansao ($C080-$C08F) -----------------------------------------------
EXP_OFF = $C080                 ; memoria principal (ROM) para leitura e escrita
EXP_A1  = $C081                 ; (A0=1) leitura da expansao; 2 acessos = escrita
EXP_A2  = $C082                 ; leitura da expansao, sem escrita
EXP_A3  = $C083                 ; leitura principal; 2 acessos = escrita
EXP_B0  = $C088
EXP_B1  = $C089
EXP_B2  = $C08A
EXP_B3  = $C08B

K_ESC   = $9B
K_SPACE = $A0

; ============================================================================
        .segment "CODE"
; ---- pontos de entrada fixos (iguais nas duas copias) ----------------------
entry:  jmp cold                ; BASE+0 : partida a frio (BRUN)
        jmp resume              ; BASE+3 : retomada apos a troca de copia

; ----------------------------------------------------------------------------
; Macros
; ----------------------------------------------------------------------------
        .macro at col,row
        ldx #col
        ldy #row
        jsr gotoxy
        .endmacro
        .macro msg label
        ldx #<label
        ldy #>label
        jsr putsz
        .endmacro

; ----------------------------------------------------------------------------
; Partida a frio
; ----------------------------------------------------------------------------
cold:   sei
        cld
        ldx #$FF
        txs
        lda MAPROM
        lda EXP_OFF
        jsr SETVID
        jsr SETKBD
        lda #0
        sta $20
        sta $22
        lda #40
        sta $21
        lda #24
        sta $23
        ; zera as variaveis (2 paginas a partir de "vars")
        lda #0
        tax
@clr:   sta vars,x
        sta vars+256,x
        inx
        bne @clr
        jsr detect
        lda #3
        sta v_mode
        jmp menu

; ----------------------------------------------------------------------------
; Retomada apos a troca de copia
; ----------------------------------------------------------------------------
resume: sei
        lda v_phase
        cmp #2
        beq @p2
        jmp pass_end            ; fase 3: de volta na copia A
@p2:    jsr phase2_base
        lda #3
        sta v_phase
        jmp handover            ; restaura a copia A e salta para ela

; ----------------------------------------------------------------------------
; Menu
; ----------------------------------------------------------------------------
menu:   jsr HOME
        at 0,0
        msg s_title
        at 0,1
        msg s_sub
        at 0,3
        msg s_det
        ; resultado da deteccao
        lda v_nblk
        bne @has
        at 0,4
        msg s_noexp
        jmp @opts
@has:   at 0,4
        msg s_expf
        lda v_nblk
        clc
        adc #$B0                ; digito
        jsr putc
        msg s_blocos
        lda v_nblk
        cmp #8
        beq @k128
        msg s_64k
        jmp @chk
@k128:  msg s_128k
@chk:   lda v_detmask
        cmp v_present
        beq @opts
        at 0,5
        msg s_warn
        lda v_detmask
        jsr puthex
@opts:  at 0,7
        msg s_o1
        at 0,8
        msg s_o2
        at 0,9
        msg s_o3
        at 0,10
        msg s_o4
        at 0,12
        msg s_o5
        jsr card
        bcc @semi
        at 0,13
        msg s_card
@semi:
        lda v_pass
        ora v_pass+1
        beq @nores
        at 0,15
        msg s_last
        at 0,16
        msg s_lastp
        ldx #5
        lda v_pass
        sta v_dec
        lda v_pass+1
        sta v_dec+1
        lda #0
        sta v_dec+2
        jsr printdec
        at 0,17
        msg s_laste
        lda v_err
        sta v_dec
        lda v_err+1
        sta v_dec+1
        lda v_err+2
        sta v_dec+2
        cmp #$0F                ; v1.03: 6 digitos; perto de 1 milhao para em 999999
        bcc @cabe
        lda #$3F
        sta v_dec
        lda #$42
        sta v_dec+1
        lda #$0F
        sta v_dec+2
@cabe:  ldx #5
        jsr printdec
@nores: at 0,22
        msg s_ver
        at 0,23
        msg s_url
@key:   jsr getkey
        cmp #$B1
        beq @m1
        cmp #$B2
        beq @m2
        cmp #$B3
        beq @m3
        cmp #$C4                ; D
        beq @md
        cmp #$D1                ; Q (o TK2000 nao tem a tecla ESC)
        beq @reboot
        cmp #K_ESC              ; fica valendo para emuladores
        beq @reboot
        jmp @key
@m1:    lda #3
        .byte $2C               ; BIT abs (pula as proximas 2 instrucoes)
@m2:    lda #1
        .byte $2C
@m3:    lda #2
        sta v_mode
        jmp runtest
@md:    jmp diag
@reboot:
        lda MAPROM
        lda EXP_OFF
        jmp (RESETV)

; ----------------------------------------------------------------------------
; Inicia o teste
; ----------------------------------------------------------------------------
runtest:
        lda #0
        sta v_stop
        sta v_pass
        sta v_pass+1
        sta v_err
        sta v_err+1
        sta v_err+2
        sta v_perr
        sta v_perr+1
        sta v_perr+2
        sta v_hasprev
        sta v_ediff
        sta v_bdiff
        ldx #26
@z:     sta v_rerr,x
        dex
        bpl @z
        ldx #8
@z2:    sta v_rdiff,x
        dex
        bpl @z2
        ldx #9
@z3:    sta l0,x
        dex
        bpl @z3
        ; limita o modo ao que existe
        lda v_nblk
        bne @ok
        lda v_mode
        and #1
        bne @m
        lda #1                  ; so expansao pedida, mas nao existe: testa a base
@m:     sta v_mode
@ok:    jsr ui_static
pass_loop:
        jsr pass_begin
        lda #1
        sta v_phase
        lda v_mode
        and #1
        beq @noB
        jsr phase1_base
@noB:   lda v_stop
        bne @abort
        lda v_mode
        and #2
        beq @noE
        jsr phase1_exp
@noE:   lda v_stop
        bne @abort
        lda v_mode
        and #1
        beq @end                ; sem base: nao ha fase 2
        lda #2
        sta v_phase
        jmp handover            ; copia A -> B e salta para B
@end:   jmp pass_end
@abort: jmp menu

; ----------------------------------------------------------------------------
; Fim de uma passada (executa na copia A)
; ----------------------------------------------------------------------------
pass_end:
        lda v_passerr
        sta v_perr
        lda v_passerr+1
        sta v_perr+1
        lda v_passerr+2
        sta v_perr+2
        lda #1
        sta v_hasprev
        inc v_pass
        bne @n
        inc v_pass+1
@n:     lda #1
        sta v_dirty
        jsr ui_counts
        lda v_stop
        beq @go
        jmp menu
@go:    jmp pass_loop

pass_begin:
        lda #0
        sta v_passerr
        sta v_passerr+1
        sta v_passerr+2
        ; zera o mapa
        ldx #0
        lda #0
@m:     sta v_map,x
        inx
        cpx #192
        bne @m
        ; blocos ausentes: marca com '-'
        ldx #0
@b:     lda v_present
        and bitmask,x
        bne @pres
        ; marca as 16 celulas do bloco x como ausentes (status 4)
        txa
        asl a
        asl a
        asl a
        asl a
        clc
        adc #64
        tay
        lda #4
        sta u_t
        lda #16
        sta u_n
@a:     lda u_t
        sta v_map,y
        iny
        dec u_n
        bne @a
@pres:  inx
        cpx #8
        bne @b
        jsr ui_grid
        lda #1
        sta v_dirty
        jsr ui_counts
        rts

; ----------------------------------------------------------------------------
; Troca de copia: copia ME<->OTHER e salta para OTHER+3
;   ME+SLOT  -> OTHER        (imagem do outro motor)
;   ME       -> OTHER+SLOT   (imagem deste motor, para restaura-la depois)
;   ME+WS    -> OTHER+WS     (variaveis)
; ----------------------------------------------------------------------------
handover:
        lda #>(ME+SLOTOFF)
        ldx #>OTHER
        ldy #>CODELEN
        jsr copypages
        lda #>ME
        ldx #>(OTHER+SLOTOFF)
        ldy #>CODELEN
        jsr copypages
        lda #>(ME+WSOFF)
        ldx #>(OTHER+WSOFF)
        ldy #4
        jsr copypages
        jmp OTHER+3

; A = pagina de origem, X = pagina de destino, Y = numero de paginas
copypages:
        sta cp_s+2
        stx cp_d+2
        sty u_n
cpy_pg:    ldy #0
cp_s:   lda $0000,y
cp_d:   sta $0000,y
        iny
        bne cp_s
        inc cp_s+2
        inc cp_d+2
        dec u_n
        bne cpy_pg
        rts

; ----------------------------------------------------------------------------
; Fases
; ----------------------------------------------------------------------------
; celulas da base (1K cada): 0-15 $0000-$3FFF, 16-25 regiao A, 26-35 regiao B,
; 36-63 resto.  Tipos: S (salva/restaura) = celulas 0,1 e 8-15.
phase1_base:
        ldx #0
@lp:    stx c_g
        cpx #16
        bcc @do
        cpx #27
        bcc @skip               ; 16..26 = regiao A (fase 2)
@do:    jsr base_cell
        lda v_stop
        bne @ret
@skip:  ldx c_g
        inx
        cpx #64
        bne @lp
@ret:   rts

phase2_base:
        ldx #16
@lp:    stx c_g
        jsr base_cell
        lda v_stop
        bne @ret
        ldx c_g
        inx
        cpx #27
        bne @lp
@ret:   rts

; testa a celula c_g da base
base_cell:
        lda c_g
        asl a
        asl a
        sta c_page              ; pagina inicial = g*4
        lda #4
        sta c_np
        lda #0
        sta c_reg
        sta c_exp
        sta c_mapram
        sta c_kind
        lda c_g
        cmp #2
        bcc @s
        cmp #8
        bcc @d
        cmp #16
        bcs @d
@s:     lda #1
        sta c_kind
@d:     lda c_g
        cmp #48
        bcc @go
        lda #1
        sta c_mapram            ; $C000-$FFFF: RAM no lugar da ROM
        lda c_g
        cmp #48
        bne @go
        lda #$C1                ; a pagina $C0 e' I/O
        sta c_page
        lda #3
        sta c_np
        jsr card                ; v1.02: interface de disco ligada?
        bcc @go
        inc c_page              ; sim: comeca em $C200
        dec c_np
@go:    jmp chunk

; v1.02: C = 1 se ha interface de disco (PROM do Disk II em $C100). O EXTC do P2 so decodifica o endereco: a PROM responde
; em $C100-$C1FF mesmo com a RAM ligada por $C05B, e o EXTM desliga a RAM. Essa pagina nao pode ser testada com ela ligada.
card:   lda $C101
        cmp #$20
        bne @nao
        lda $C103
        bne @nao
        lda $C105
        cmp #$03
        bne @nao
        sec
        rts
@nao:   clc
        rts

phase1_exp:
        lda #0
        sta c_blk
@blk:   ldx c_blk
        lda v_present
        and bitmask,x
        beq @next
        lda #0
        sta c_cell
@cel:   jsr exp_cell
        lda v_stop
        bne @ret
        inc c_cell
        lda c_cell
        cmp #16
        bne @cel
@next:  inc c_blk
        lda c_blk
        cmp #8
        bne @blk
@ret:   rts

; testa a celula c_cell do bloco c_blk
exp_cell:
        lda c_blk
        asl a
        asl a
        asl a
        asl a
        clc
        adc c_cell
        adc #64
        sta c_g
        lda c_blk
        clc
        adc #1
        sta c_reg
        lda #4
        sta c_np
        lda #0
        sta c_kind
        sta c_mapram
        lda #1
        sta c_exp
        lda c_cell
        cmp #4
        bcs @notA
        ; banco A, paginas $D0-$DF
        lda #0
        sta c_bank
        lda c_cell
        asl a
        asl a
        clc
        adc #$D0
        sta c_page
        jmp chunk
@notA:  cmp #8
        bcs @up
        lda #1
        sta c_bank
        lda c_cell
        sec
        sbc #4
        asl a
        asl a
        clc
        adc #$D0
        sta c_page
        jmp chunk
@up:    lda #0
        sta c_bank
        lda c_cell
        sec
        sbc #8
        asl a
        asl a
        clc
        adc #$E0
        sta c_page
        jmp chunk

; ----------------------------------------------------------------------------
; chunk: testa c_np paginas a partir de c_page
; ----------------------------------------------------------------------------
chunk:  jsr ui_chunk_begin
        lda #0
        sta c_bad
        lda c_np
        sta c_cnt
        lda c_page
        sta c_p
        lda c_exp
        beq @noexp
        jsr exp_enter
@noexp: lda c_mapram
        beq @nomap
        lda MAPRAM
@nomap:
@lp:    lda c_p
        ldx c_kind
        jsr testpage
        jsr acct_page
        inc c_p
        dec c_cnt
        bne @lp
        lda c_mapram
        beq @nom2
        lda MAPROM
@nom2:  lda c_exp
        beq @noe2
        lda EXP_OFF
@noe2:  jsr ui_chunk_end
        jsr poll_keys
        rts

; seleciona bloco c_blk e modo leitura+escrita no banco c_bank
exp_enter:
        ldx c_blk
        jsr exp_select
        lda c_bank
        bne exp_rw_b
exp_rw_a:
        lda EXP_OFF             ; A0=0 -> zera o "acesso anterior"
        lda EXP_A1
        lda EXP_A1              ; 2o acesso com A0=1 -> escrita liberada
        rts
exp_rw_b:
        lda EXP_B0
        lda EXP_B1
        lda EXP_B1
        rts
; X = bloco (0-7): acessa $C084+x (blocos 0-3) ou $C08C+(x-4) (blocos 4-7)
exp_select:
        lda blksel,x
        sta @es+1
@es:    lda $C084
        rts

; ----------------------------------------------------------------------------
; acct_page: soma os erros da pagina testada
; ----------------------------------------------------------------------------
acct_page:
        lda tp_cnt
        ora tp_cnt+1
        bne @err
        rts
@err:   lda #1
        sta c_bad
        sta v_dirty
        clc
        lda v_err
        adc tp_cnt
        sta v_err
        lda v_err+1
        adc tp_cnt+1
        sta v_err+1
        lda v_err+2
        adc #0
        sta v_err+2
        clc
        lda v_passerr
        adc tp_cnt
        sta v_passerr
        lda v_passerr+1
        adc tp_cnt+1
        sta v_passerr+1
        lda v_passerr+2
        adc #0
        sta v_passerr+2
        ; erros da regiao
        lda c_reg
        asl a
        clc
        adc c_reg
        tax
        clc
        lda v_rerr,x
        adc tp_cnt
        sta v_rerr,x
        lda v_rerr+1,x
        adc tp_cnt+1
        sta v_rerr+1,x
        lda v_rerr+2,x
        adc #0
        sta v_rerr+2,x
        ldx c_reg
        lda v_rdiff,x
        ora tp_diff
        sta v_rdiff,x
        ; bits (base / expansao)
        lda c_reg
        bne @e
        lda v_bdiff
        ora tp_diff
        sta v_bdiff
        jmp @lg
@e:     lda v_ediff
        ora tp_diff
        sta v_ediff
@lg:    ; log: l1 = l0; l0 = novo
        ldx #4
@sh:    lda l0,x
        sta l1,x
        dex
        bpl @sh
        lda tp_idx
        sta l0
        lda c_p
        sta l0+1
        lda tp_fex
        sta l0+2
        lda tp_fgot
        sta l0+3
        lda c_reg
        sta l0+4
        lda v_haserr
        cmp #2
        bcs @lgd
        inc v_haserr
@lgd:   rts

; ----------------------------------------------------------------------------
; Teste de uma pagina (256 bytes)
;   entrada: A = pagina, X = tipo (0 = destrutivo, 1 = salva/restaura)
;   NAO usa pilha nem pagina zero (pode testar as paginas 0 e 1).
;   saida: tp_cnt (erros), tp_idx/tp_fex/tp_fgot (1o erro), tp_diff (bits)
; ----------------------------------------------------------------------------
        .macro tp_err back
        .local @a, @b
        sta tp_got
        inc tp_cnt
        bne @a
        inc tp_cnt+1
@a:     lda tp_flag
        bne @b
        inc tp_flag
        sty tp_idx
        lda tp_got
        sta tp_fgot
        lda tp_ex
        sta tp_fex
@b:     lda tp_got
        eor tp_ex
        ora tp_diff
        sta tp_diff
        jmp back
        .endmacro

testpage:
        sta tp_page
        stx tp_kind
        sta p_sv+2
        sta p_rs+2
        sta p_w1+2
        sta p_v1+2
        sta p_w2+2
        sta p_v2+2
        sta p_a1+1
        sta p_a2+1
        lda #0
        sta tp_cnt
        sta tp_cnt+1
        sta tp_flag
        sta tp_diff
        lda tp_kind
        beq tpq_nosave
        ldy #0
p_sv:   lda $0000,y
        sta savebuf,y
        iny
        bne p_sv
tpq_nosave:
        ; --- padroes constantes ---
        ldx #0
tpq_cl:    lda pat_tab,x
        sta tp_ex
        ldy #0
p_w1:   sta $0000,y
        iny
        bne p_w1
        ldy #0
p_v1:   lda $0000,y
        cmp tp_ex
        bne tpq_e1
tpq_v1n:   iny
        bne p_v1
        inx
        cpx #4
        bne tpq_cl
        jmp tpq_addr
tpq_e1:    tp_err tpq_v1n
        ; --- padroes de endereco ---
tpq_addr:  ldx #0
tpq_al:    lda mask_tab,x
        sta p_a1m+1
        sta p_a2m+1
        ldy #0
p_aw:   tya
p_a1:   eor #0
p_a1m:  eor #0
p_w2:   sta $0000,y
        iny
        bne p_aw
        ldy #0
p_av:   tya
p_a2:   eor #0
p_a2m:  eor #0
        sta tp_ex
p_v2:   lda $0000,y
        cmp tp_ex
        bne tpq_e2
tpq_v2n:   iny
        bne p_av
        inx
        cpx #2
        bne tpq_al
        jmp tpq_fin
tpq_e2:    tp_err tpq_v2n
tpq_fin:   lda tp_kind
        beq tpq_done
        ldy #0
tpq_rs:    lda savebuf,y
p_rs:   sta $0000,y
        iny
        bne tpq_rs
tpq_done:  rts

pat_tab:  .byte $00,$FF,$55,$AA
mask_tab: .byte $00,$FF
bitmask:  .byte $01,$02,$04,$08,$10,$20,$40,$80
blksel:   .byte $84,$85,$86,$87,$8C,$8D,$8E,$8F
tagtab:   .byte $0B,$1C,$2D,$3E,$4F,$60,$71,$82

; ----------------------------------------------------------------------------
; Teclado
; ----------------------------------------------------------------------------
getkey:                          ; espera soltar, depois espera uma tecla
@r:     jsr KEYPOLL
        bcs @r
@p:     jsr KEYPOLL
        bcc @p
        rts

poll_keys:
        jsr KEYPOLL
        bcc @ret
        cmp #K_ESC
        beq @stop
        cmp #$D1                ; Q
        beq @stop
        cmp #K_SPACE
        bne @ret
        ; pausa
        at 0,4
        msg s_pause
@rel:   jsr KEYPOLL
        bcs @rel
@wk:    jsr KEYPOLL
        bcc @wk
        cmp #K_ESC
        beq @stop
        cmp #$D1                ; Q tambem para durante a pausa
        beq @stop
@rel2:  jsr KEYPOLL
        bcs @rel2
        at 0,4
        msg s_r4
        lda #1
        sta v_dirty
@ret:   rts
@stop:  lda #1
        sta v_stop
        rts

; ----------------------------------------------------------------------------
; Deteccao da expansao
;   v_detmask = blocos que passaram no teste de assinatura
;   v_present = blocos que serao testados (0, $0F ou $FF)
;   v_nblk    = 0, 4 ou 8
; ----------------------------------------------------------------------------
detect: lda MAPROM
        lda EXP_OFF
        ; grava as assinaturas, do bloco 7 ao 0 (se os blocos 4-7 forem copias
        ; dos 0-3, as assinaturas dos blocos 0-3 gravadas depois vencem e os
        ; blocos 4-7 falham na conferencia)
        ldx #7
@w:     stx c_blk
        lda #0
        sta c_bank
        jsr exp_enter
        ldx c_blk
        lda tagtab,x
        sta $D000               ; banco A
        sta $E000
        eor #$FF
        sta $FFFF
        lda #1
        sta c_bank
        jsr exp_enter
        ldx c_blk
        lda tagtab,x
        eor #$5A
        sta $D000               ; banco B
        lda EXP_OFF
        ldx c_blk
        dex
        bpl @w
        ; confere
        lda #0
        sta v_detmask
        ldx #0
@r:     stx c_blk
        lda #0
        sta c_bank
        jsr exp_enter
        ldx c_blk
        lda tagtab,x
        cmp $D000
        bne @bad
        cmp $E000
        bne @bad
        eor #$FF
        cmp $FFFF
        bne @bad
        lda #1
        sta c_bank
        jsr exp_enter
        ldx c_blk
        lda tagtab,x
        eor #$5A
        cmp $D000
        bne @bad
        lda EXP_OFF
        ldx c_blk
        lda v_detmask
        ora bitmask,x
        sta v_detmask
        jmp @nx
@bad:   lda EXP_OFF
@nx:    ldx c_blk
        inx
        cpx #8
        bne @r
        ; decide o tamanho
        lda #0
        sta v_nblk
        sta v_present
        lda v_detmask
        and #$F0
        beq @low
        lda #8
        sta v_nblk
        lda #$FF
        sta v_present
        rts
@low:   lda v_detmask
        and #$0F
        beq @none
        lda #4
        sta v_nblk
        lda #$0F
        sta v_present
@none:  rts

; ----------------------------------------------------------------------------
; Diagnostico dos modos da expansao ($C080-$C08B): confronta o hardware com o
; modelo deduzido do esquema (folha TO112, ver manual).
; Para cada modo: (1) a expansao recebe uma marca T1 em $E100 (modo R/W);
; (2) entra no modo; (3) le $E100: se vier T1 a LEITURA e' da expansao, senao
; da memoria principal (ROM); (4) grava T2 em $E100; (5) volta ao modo R/W e
; le $E100: se vier T2 a ESCRITA foi para a expansao.
; ----------------------------------------------------------------------------
diag:   lda MAPROM
        jsr HOME
        at 0,0
        msg s_dtitle
        at 0,2
        msg s_dhead
        lda #0
        sta d_i
        sta d_bad
@lp:    lda d_i
        clc
        adc #3
        tay
        ldx #0
        jsr gotoxy
        ldx d_i
        lda dn_lo,x
        tax
        ldy d_i
        lda dn_hi,y
        tay
        jsr putsz               ; nome do modo
        ; marca T1 / T2
        ldx #0
        jsr exp_select
        lda EXP_OFF
        lda $E100               ; byte da ROM
        eor #$FF
        sta d_t1
        eor #$55
        sta d_t2
        jsr exp_rw_a
        lda d_t1
        sta $E100
        ; entra no modo em teste
        ldx d_i
        lda dm_lo,x
        sta @dj+1
        lda dm_hi,x
        sta @dj+2
@dj:    jsr $0000
        lda $E100               ; leitura
        eor d_t1
        bne @rdmain
        lda #1                  ; leitura da expansao
        .byte $2C
@rdmain:
        lda #0
        sta d_rd
        lda d_t2
        sta $E100               ; escrita
        jsr exp_rw_a
        lda $E100
        eor d_t2
        bne @wrno
        lda #1
        .byte $2C
@wrno:  lda #0
        sta d_wr
        lda EXP_OFF
        ; mostra
        ldx #11
        lda d_i
        clc
        adc #3
        tay
        jsr gotoxy
        lda d_rd
        beq @r0
        msg s_exp
        jmp @rw
@r0:    msg s_main
@rw:    ldx #20
        lda d_i
        clc
        adc #3
        tay
        jsr gotoxy
        lda d_wr
        beq @w0
        msg s_exp
        jmp @cmp
@w0:    msg s_none
@cmp:   ldx #29
        lda d_i
        clc
        adc #3
        tay
        jsr gotoxy
        ldx d_i
        lda d_rd
        cmp exp_rd,x
        bne @diff
        lda d_wr
        cmp exp_wr,x
        bne @diff
        msg s_ok
        jmp @nx
@diff:  msg s_diff
        inc d_bad
@nx:    inc d_i
        lda d_i
        cmp #10
        beq @sum
        jmp @lp
@sum:   at 0,14
        lda d_bad
        bne @bd
        msg s_dok
        jmp @end
@bd:    msg s_dbad
@end:   at 0,16
        msg s_dblk
        lda v_detmask
        jsr puthex
        at 0,17
        msg s_dnb
        lda v_nblk
        clc
        adc #$B0
        jsr putc
        at 0,23
        msg s_anykey
        jsr getkey
        jmp menu

; stubs de acesso (cada um deixa a expansao no modo indicado)
dm0:    lda EXP_OFF
        rts
dm1:    lda EXP_OFF
        lda EXP_A1
        rts
dm2:    lda EXP_OFF
        lda EXP_A1
        lda EXP_A1
        rts
dm3:    lda EXP_OFF
        lda EXP_A2
        rts
dm4:    lda EXP_OFF
        lda EXP_A3
        rts
dm5:    lda EXP_OFF
        lda EXP_A3
        lda EXP_A3
        rts
dm6:    lda EXP_B0
        rts
dm7:    lda EXP_B0
        lda EXP_B1
        lda EXP_B1
        rts
dm8:    lda EXP_B0
        lda EXP_B2
        rts
dm9:    lda EXP_B0
        lda EXP_B3
        lda EXP_B3
        rts
dm_lo:  .byte <dm0,<dm1,<dm2,<dm3,<dm4,<dm5,<dm6,<dm7,<dm8,<dm9
dm_hi:  .byte >dm0,>dm1,>dm2,>dm3,>dm4,>dm5,>dm6,>dm7,>dm8,>dm9
; resultado esperado pelo esquema: leitura (1 = expansao) e escrita (1 = expansao)
exp_rd: .byte 0,1,1,1,0,0,0,1,1,0
exp_wr: .byte 0,0,1,0,0,1,0,1,0,1
dn_lo:  .byte <n0,<n1,<n2,<n3,<n4,<n5,<n6,<n7,<n8,<n9
dn_hi:  .byte >n0,>n1,>n2,>n3,>n4,>n5,>n6,>n7,>n8,>n9
n0:     .byte "C080     ",0
n1:     .byte "C081     ",0
n2:     .byte "C081 X2  ",0
n3:     .byte "C082     ",0
n4:     .byte "C083     ",0
n5:     .byte "C083 X2  ",0
n6:     .byte "C088     ",0
n7:     .byte "C089 X2  ",0
n8:     .byte "C08A     ",0
n9:     .byte "C08B X2  ",0

; ----------------------------------------------------------------------------
; Texto: utilitarios
; ----------------------------------------------------------------------------
gotoxy: stx CH
        sty CV
        rts

putc:   ora #$80
        stx u_x
        sty u_y
        jsr COUT
        ldx u_x
        ldy u_y
        rts

puthex: stx u_x
        sty u_y
        jsr PRBYTE
        ldx u_x
        ldy u_y
        rts

; X/Y = endereco da string (terminada em 0)
putsz:  stx @ps+1
        sty @ps+2
        ldy #0
@ps:    lda $0000,y
        beq @e
        sty u_t
        jsr putc
        ldy u_t
        iny
        bne @ps
@e:     rts

; imprime v_dec (24 bits) com X+1 digitos (X = 7 -> 8 digitos)
printdec:
@dg:    ldy #0
@try:   sec
        lda v_dec
        sbc pow0,x
        sta v_tmp
        lda v_dec+1
        sbc pow1,x
        sta v_tmp+1
        lda v_dec+2
        sbc pow2,x
        bcc @pr
        sta v_dec+2
        lda v_tmp
        sta v_dec
        lda v_tmp+1
        sta v_dec+1
        iny
        jmp @try
@pr:    tya
        ora #$30
        stx u_pd
        jsr putc
        ldx u_pd
        dex
        bpl @dg
        rts
pow0:   .byte <1,<10,<100,<1000,<10000,<100000,<1000000,<10000000
pow1:   .byte >1,>10,>100,>1000,>10000,<(100000>>8),<(1000000>>8),<(10000000>>8)
pow2:   .byte 0,0,0,0,0,<(100000>>16),<(1000000>>16),<(10000000>>16)

; ----------------------------------------------------------------------------
; Interface do teste
; ----------------------------------------------------------------------------
ui_static:
        jsr HOME
        at 0,0
        msg s_title
        at 0,1
        msg s_keys
        at 0,2
        msg s_r2
        at 0,4
        msg s_r4
        at 0,5
        msg s_r5
        at 0,7
        msg s_r7
        at 0,12
        msg s_r12
        ; rotulos das linhas da base
        at 0,8
        msg s_l0
        at 0,9
        msg s_l1
        at 0,10
        msg s_l2
        at 0,11
        msg s_l3
        ; rotulos dos blocos
        ldx #0
@bl:    stx u_i
        txa
        clc
        adc #13
        tay
        ldx #0
        jsr gotoxy
        lda #'B'
        jsr putc
        lda u_i
        clc
        adc #$B0
        jsr putc
        ldx u_i
        inx
        cpx #8
        bne @bl
        rts

; desenha todas as celulas conforme v_map
ui_grid:
        ldx #0
@g:     stx u_i
        lda v_map,x
        jsr ui_cell_x
        ldx u_i
        inx
        cpx #192
        bne @g
        rts

; X = celula global (0..191), A = estado (0 '.', 1 '#', 2 'X', 3 '*', 4 '-')
ui_cell_x:
        tay
        lda cellch,y
        sta u_c
        cpx #64
        bcs @exp
        ; base: linha 8 + g/16, coluna 5 + g%16
        txa
        lsr a
        lsr a
        lsr a
        lsr a
        clc
        adc #8
        tay
        txa
        and #$0F
        clc
        adc #5
        tax
        jmp @put
@exp:   txa
        sec
        sbc #64
        pha
        lsr a
        lsr a
        lsr a
        lsr a
        clc
        adc #13
        tay
        pla
        and #$0F
        clc
        adc #3
        tax
@put:   jsr gotoxy
        lda u_c
        jmp putc

cellch: .byte '.','#','X','*','-'

; -- inicio de um chunk: marca a celula '*', mostra faixa/regiao e o "ativo"
ui_chunk_begin:
        ldx c_g
        lda #3
        jsr ui_cell_x
        at 0,3
        msg s_blk39
        at 0,3
        msg s_r3
        lda c_page
        jsr puthex
        lda #'0'
        jsr putc
        lda #'0'
        jsr putc
        lda #'-'
        jsr putc
        lda #'$'
        jsr putc
        lda c_page
        clc
        adc c_np
        sec
        sbc #1
        jsr puthex
        lda #'F'
        jsr putc
        lda #'F'
        jsr putc
        lda #' '
        jsr putc
        lda c_exp
        bne @e
        msg s_base
        jmp @sp
@e:     msg s_expb
        lda c_blk
        clc
        adc #$B0
        jsr putc
        lda #' '
        jsr putc
        lda c_bank
        bne @bb
        lda c_page
        cmp #$E0
        bcs @up
        msg s_bancoA
        jmp @sp
@bb:    msg s_bancoB
        jmp @sp
@up:    msg s_alta
@sp:    ; "ativo": gira
        at 7,4
        inc v_spin
        lda v_spin
        and #3
        tax
        lda spin,x
        jmp putc
spin:   .byte '-','+','*','+'

; -- fim de um chunk
ui_chunk_end:
        ldx c_g
        lda c_bad
        beq @ok
        lda #2
        .byte $2C
@ok:    lda #1
        sta u_s
        lda u_s
        ldx c_g
        sta v_map,x
        jsr ui_cell_x
        lda v_dirty
        beq @r
        jsr ui_counts
@r:     rts

; -- contadores
ui_counts:
        lda #0
        sta v_dirty
        ; linha 2: passada e erros
        at 8,2
        lda v_pass
        sta v_dec
        lda v_pass+1
        sta v_dec+1
        lda #0
        sta v_dec+2
        ldx #5
        jsr printdec
        at 22,2
        lda v_err
        sta v_dec
        lda v_err+1
        sta v_dec+1
        lda v_err+2
        sta v_dec+2
        ldx #7
        jsr printdec
        ; linha 4: passada anterior
        lda v_hasprev
        beq @nop
        at 20,4
        lda v_perr
        sta v_dec
        lda v_perr+1
        sta v_dec+1
        lda v_perr+2
        sta v_dec+2
        ldx #7
        jsr printdec
@nop:   ; linha 5: bits com erro
        at 20,5
        lda v_bdiff
        jsr puthex
        at 27,5
        lda v_ediff
        jsr puthex
        ; base
        at 32,7
        ldx #0
        jsr print_rerr
        ; blocos
        lda #0
        sta u_i
@bk:    lda u_i
        clc
        adc #13
        tay
        ldx #24
        jsr gotoxy
        lda u_i
        clc
        adc #1
        tax
        jsr print_rerr
        lda u_i
        clc
        adc #13
        tay
        ldx #36
        jsr gotoxy
        ldx u_i
        inx
        lda v_rdiff,x
        jsr puthex
        inc u_i
        lda u_i
        cmp #8
        bne @bk
        ; erros recentes
        lda v_haserr
        beq @ret
        at 0,22
        ldx #0
        jsr print_log
        lda v_haserr
        cmp #2
        bcc @ret
        at 0,23
        ldx #5
        jsr print_log
@ret:   rts

; imprime o contador de erros da regiao X com 6 digitos
print_rerr:
        txa
        asl a
        stx u_t
        clc
        adc u_t
        tax
        lda v_rerr,x
        sta v_dec
        lda v_rerr+1,x
        sta v_dec+1
        lda v_rerr+2,x
        sta v_dec+2
        ldx #5
        jmp printdec

; imprime a linha de log que comeca em l0+X (l0 ou l1)
print_log:
        lda l0,x
        cmp #0
        stx u_x2
        lda l0+4,x
        bne @any
        ; sem valor de regiao: pode ser erro em $xx00 da base; usa flag em u_t
@any:   msg s_lg1
        ldx u_x2
        lda l0+1,x
        jsr puthex
        lda l0,x
        jsr puthex
        msg s_lg2
        ldx u_x2
        lda l0+2,x
        jsr puthex
        msg s_lg3
        ldx u_x2
        lda l0+3,x
        jsr puthex
        lda #' '
        jsr putc
        ldx u_x2
        lda l0+4,x
        bne @ex
        msg s_basel
        rts
@ex:    pha
        msg s_expb
        pla
        clc
        adc #$AF                ; bloco = reg-1 -> digito
        jsr putc
        msg s_padl
        rts

; ----------------------------------------------------------------------------
; Textos (ASCII; o bit 7 e' acrescentado ao imprimir)
; ----------------------------------------------------------------------------
s_title: .byte "TK2000 MEMTEST V1.03  TABAJARA LABS",0
s_sub:   .byte "RAMTEST: BASE 64K + EXPANSAO 64/128K",0
s_keys:  .byte "ESPACO=PAUSA  Q=PARAR (VOLTA AO MENU)",0
s_r2:    .byte "PASSADA 000000  ERROS 00000000",0
s_r3:    .byte "TESTANDO $",0
s_r4:    .byte "ATIVO:    ANTERIOR: 00000000     ",0
s_pause: .byte "PAUSADO - APERTE UMA TECLA       ",0
s_r5:    .byte "BITS COM ERRO: BASE 00 EXP 00",0
s_r7:    .byte "BASE 64K (CADA . = 1K)      ERR 000000",0
s_r12:   .byte "EXPANSAO (1 LINHA = 16K, . = 1K)",0
s_l0:    .byte "0000",0
s_l1:    .byte "4000",0
s_l2:    .byte "8000",0
s_l3:    .byte "C000",0
s_base:  .byte "BASE RAM       ",0
s_basel: .byte "BASE      ",0
s_padl:  .byte "         ",0
s_blk39: .byte "                                       ",0
s_expb:  .byte "EXP B",0
s_bancoA: .byte "BANCO A  ",0
s_bancoB: .byte "BANCO B  ",0
s_alta:  .byte "PARTE ALTA",0
s_lg1:   .byte "ERRO $",0
s_lg2:   .byte " ESP:",0
s_lg3:   .byte " LIDO:",0
s_det:   .byte "EXPANSAO DE MEMORIA:",0
s_noexp: .byte "NAO DETECTADA (SO A BASE SERA TESTADA)",0
s_expf:  .byte "DETECTADA: ",0
s_blocos: .byte " BLOCOS DE 16K = ",0
s_64k:   .byte "64K",0
s_128k:  .byte "128K",0
s_warn:  .byte "ATENCAO: BLOCOS QUE RESPONDERAM: $",0
s_o1:    .byte "1 - TESTE COMPLETO (BASE + EXPANSAO)",0
s_o2:    .byte "2 - SOMENTE BASE (64K)",0
s_o3:    .byte "3 - SOMENTE EXPANSAO",0
s_o4:    .byte "D - DIAGNOSTICO DA EXPANSAO",0
s_o5:    .byte "Q - REINICIAR O COMPUTADOR",0
s_card:  .byte "INTERFACE DE DISCO: PULA $C100-$C1FF",0
s_last:  .byte "ULTIMO TESTE:",0
s_lastp: .byte "  PASSADAS COMPLETAS: ",0
s_laste: .byte "  ERROS TOTAIS: ",0
s_ver:   .byte "VERSAO 1.03 - "
         .include "data.inc"
         .byte 0
s_url:   .byte "GITHUB.COM/TABAJARALABS/TK2000-MEMTEST",0
s_dtitle: .byte "DIAGNOSTICO DA EXPANSAO (ESQ. TO112)",0
s_dhead: .byte "MODO      LEITURA  GRAVACAO  ESQUEMA",0
s_exp:   .byte "EXPANSAO",0
s_main:  .byte "ROM     ",0
s_none:  .byte "NENHUMA ",0
s_ok:    .byte "OK    ",0
s_diff:  .byte "DIFERE",0
s_dok:   .byte "TODOS OS MODOS COMO NO ESQUEMA",0
s_dbad:  .byte "HA MODOS DIFERENTES DO ESQUEMA",0
s_dblk:  .byte "MASCARA DE BLOCOS DETECTADOS: $",0
s_dnb:   .byte "BLOCOS A TESTAR: ",0
s_anykey: .byte "APERTE UMA TECLA",0



; ============================================================================
;  Imagem do outro motor (so na copia A; a B carrega o slot vazio)
; ============================================================================
        .segment "SLOT"
        .if ROLE = 0
        .incbin "memtest_B.bin",0,$1400
        .endif

; ============================================================================
;  Variaveis (area de trabalho, copiada entre as duas copias)
; ============================================================================
        .segment "BSS"
savebuf:  .res 256
vars:
v_phase:  .res 1
v_mode:   .res 1
v_stop:   .res 1
v_present: .res 1
v_detmask: .res 1
v_nblk:   .res 1
v_pass:   .res 2
v_err:    .res 3
v_perr:   .res 3
v_passerr: .res 3
v_dirty:  .res 1
v_spin:   .res 1
v_hasprev: .res 1
v_haserr: .res 1
v_bdiff:  .res 1
v_ediff:  .res 1
v_rerr:   .res 27
v_rdiff:  .res 9
v_map:    .res 192
l0:       .res 5
l1:       .res 5
c_g:      .res 1
c_page:   .res 1
c_np:     .res 1
c_cnt:    .res 1
c_kind:   .res 1
c_reg:    .res 1
c_mapram: .res 1
c_exp:    .res 1
c_blk:    .res 1
c_cell:   .res 1
c_bank:   .res 1
c_bad:    .res 1
c_p:      .res 1
tp_kind:  .res 1
tp_page:  .res 1
tp_ex:    .res 1
tp_got:   .res 1
tp_cnt:   .res 2
tp_flag:  .res 1
tp_idx:   .res 1
tp_fex:   .res 1
tp_fgot:  .res 1
tp_diff:  .res 1
u_x:      .res 1
u_y:      .res 1
u_t:      .res 1
u_n:      .res 1
u_i:      .res 1
u_c:      .res 1
u_s:      .res 1
u_pd:     .res 1
u_x2:     .res 1
v_dec:    .res 3
v_tmp:    .res 3
d_i:      .res 1
d_bad:    .res 1
d_t1:     .res 1
d_t2:     .res 1
d_rd:     .res 1
d_wr:     .res 1
