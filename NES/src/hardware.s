.export nmi, _video_wait, _pad_read
.export _oam, _frame_ready, _nmi_count
.export _scroll_x, _scroll_nt, _video_mask
.export _column_pending, _column_hi, _column_lo, _column_data
.export _hide_sprites, _sprite, _sprite_text
.export _hud_copy, _sprite_tail
.import _sprites
.importzp sp, ptr1

.segment "OAM"
_oam: .res 256

.segment "BSS"
_frame_ready: .res 1
_nmi_count: .res 1
_scroll_x: .res 1
_scroll_nt: .res 1
_video_mask: .res 1
_column_pending: .res 1
_column_hi: .res 1
_column_lo: .res 1
_column_data: .res 24
pad: .res 1
sprite_attr: .res 1
text_x: .res 1
text_y: .res 1

.segment "CODE"
nmi:
    pha
    txa
    pha
    tya
    pha
    inc _nmi_count
    lda _frame_ready
    beq @done
    lda #0
    sta $2003
    lda #2
    sta $4014
    bit $2002
    lda _column_pending
    beq @scroll
    lda #$8c
    sta $2000
    lda _column_hi
    sta $2006
    lda _column_lo
    sta $2006
    ldx #0
@column:
    lda _column_data,x
    sta $2007
    inx
    cpx #24
    bne @column
    lda #0
    sta _column_pending
@scroll:
    bit $2002
    lda _scroll_nt
    ora #$88
    sta $2000
    lda _scroll_x
    sta $2005
    lda #0
    sta $2005
    lda _video_mask
    sta $2001
    lda #0
    sta _frame_ready
@done:
    pla
    tay
    pla
    tax
    pla
    rti

_video_wait:
    lda #1
    sta _frame_ready
@wait:
    lda _frame_ready
    bne @wait
    rts

_pad_read:
    lda #1
    sta $4016
    lda #0
    sta $4016
    sta pad
    ldx #8
@read:
    lda $4016
    lsr a
    rol pad
    dex
    bne @read
    lda pad
    ldx #0
    rts

_hide_sprites:
    lda #$f0
    ldx #0
@hide:
    sta _oam,x
    inx
    inx
    inx
    inx
    bne @hide
    stx _sprites
    rts

_sprite_tail:
    lda _sprites
    cmp #64
    bcs @end
    asl a
    asl a
    tax
    lda #$f0
@hide:
    sta _oam,x
    inx
    inx
    inx
    inx
    bne @hide
@end:
    rts

; cc65 fastcall: attr in A, then tile,y-low,y-high,x-low,x-high on C stack.
_sprite:
    sta sprite_attr
    lda _sprites
    cmp #64
    bcs @return
    asl a
    asl a
    tax
    ldy #4
    lda (sp),y
    bne @return
    dey
    lda (sp),y
    cmp #248
    bcs @return
    sta _oam+3,x
    dey
    lda (sp),y
    bne @return
    dey
    lda (sp),y
    cmp #232
    bcs @return
    sec
    sbc #1
    sta _oam,x
    dey
    lda (sp),y
    sta _oam+1,x
    lda sprite_attr
    sta _oam+2,x
    inc _sprites
@return:
    lda #5
    clc
    adc sp
    sta sp
    bcc :+
    inc sp+1
:
    rts

; Short HUD strings, fixed screen coordinates, no general clipping needed.
_sprite_text:
    sta ptr1
    stx ptr1+1
    ldy #0
    lda (sp),y
    sec
    sbc #1
    sta text_y
    iny
    lda (sp),y
    sta text_x
    lda _sprites
    asl a
    asl a
    tax
    ldy #0
@char:
    lda (ptr1),y
    beq @end
    sta _oam+1,x
    lda text_y
    sta _oam,x
    lda text_x
    sta _oam+3,x
    clc
    adc #8
    sta text_x
    lda #0
    sta _oam+2,x
    inx
    inx
    inx
    inx
    inc _sprites
    iny
    bne @char
@end:
    lda #2
    clc
    adc sp
    sta sp
    bcc :+
    inc sp+1
:
    rts

_hud_copy:
    sta ptr1
    stx ptr1+1
    ldy #0
    lda (sp),y
    asl a
    asl a
    tax
@tile:
    lda (ptr1),y
    beq @end
    sta _oam+1,x
    inx
    inx
    inx
    inx
    iny
    bne @tile
@end:
    inc sp
    bne :+
    inc sp+1
:
    rts
