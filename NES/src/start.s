.export __STARTUP__ : absolute = 1
.import _main, zerobss, copydata
.importzp sp
.import nmi

.segment "HEADER"
.byte "NES", $1a
.byte 2, 1
; NROM-256, vertical mirroring, battery-backed 8 KB PRG RAM.
.byte $03, $00, $01, $00, $00, $00, $00, $00, $00, $00

.segment "STARTUP"
reset:
    sei
    cld
    ldx #$40
    stx $4017
    ldx #$ff
    txs
    inx
    stx $2000
    stx $2001
    stx $4010
    stx $4015
    bit $2002
@wait1:
    bit $2002
    bpl @wait1
    lda #0
    ldx #0
@clear:
    sta $0000,x
    sta $0100,x
    sta $0200,x
    sta $0300,x
    sta $0400,x
    sta $0500,x
    sta $0600,x
    sta $0700,x
    inx
    bne @clear
@wait2:
    bit $2002
    bpl @wait2
    lda #$00
    sta sp
    lda #$08
    sta sp+1
    jsr zerobss
    jsr copydata
    jsr _main
@halt:
    jmp @halt

irq:
    rti

.segment "VECTORS"
.addr nmi, reset, irq

.segment "CHARS"
.incbin "build/tiles.chr"
