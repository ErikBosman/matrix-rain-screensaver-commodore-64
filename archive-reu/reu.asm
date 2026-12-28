; ============================================================
;  MATRIX RAIN - Ultimate 64 version: 48 MHz + REU
;
;  The normal rain engine writes to a virtual text screen. Each
;  frame this code turns it into a bitmap, in which every cell
;  fades smoothly through 16 brightness levels. The REU holds 64
;  precalculated frames of a turning Commodore logo; the current
;  one is fetched by DMA and used as a mask: inside the logo the
;  characters are drawn inverted.
; ============================================================

bitmap  = $6000
tiles   = $8000             ; 16 levels x 64 glyphs x 8 bytes
itiles  = $a000             ; the same, inverted
ghold   = $c000             ; glyph per cell, kept while it fades out
dlev    = $c400             ; what is on the bitmap: brightness
dgl     = $c800             ;  and glyph
gidx    = $cc00             ; screen code -> glyph, $ff = empty
tgt     = $cd00             ; screen code -> brightness
mul8lo  = $ce00
mul8hi  = $cf00
fbuf    = $e000             ; current logo frame: 2880 bytes of mask
fcol    = fbuf+LH*LW*8      ;  and 360 colours
llev    = $ed00             ; brightness of the logo, per cell
latch   = $ee80             ; 0 = off, 1 = on, >1 = just hit (white)

LW      = 20                ; logo in cells
LH      = 18
LX      = 10
LY      = 3
FRAMES  = 64
FLEN    = LW*LH*9
FPAGES  = 13                ; REU pages per frame
SIGBANK = 3                 ; signature at $03ff00
BLUE    = $e0
RED     = $20

decs    = zpfree
fcnt    = decs+1
lstate  = fcnt+1            ; 0 none 1 appears 2 turns 3 dissolves
lframe  = lstate+1
ltim    = lframe+1          ; 16 bits
late    = ltim+2            ; 1 = cells also switch without a drop
alive   = late+1
lev     = alive+1
bp      = lev+1             ; bitmap
tp      = bp+2              ; tile
vp      = tp+2              ; inverted tile
pgh      = vp+2              ; ghold, cur, colours, virtual colours
pu      = pgh+2
ps      = pu+2
        .cerror ps+2 > $100, "zero page full"
; scratch space of the engine that is free while rendering
pv      = ptr
pl      = ptr2
pt      = tlo
pc      = dbits             ; and row
mp      = oldn              ; and nn: mask
rowcnt  = nb

; ------------------------------------------------------------
;  switch the bitmap on / everything back to normal
; ------------------------------------------------------------
vidon   ldx #0
-       txa
        and #63
        tay
        lda #0
        .for pg in range(4)
        sta cur+pg*256,x
        sta vicscr+pg*256,x
        sta col+pg*256,x
        .endfor
        lda glyphs,x            ; never empty: the logo needs glyphs
        .for pg in range(4)
        sta ghold+pg*256,x
        .endfor
        lda #$ff
        .for pg in range(4)
        sta dlev+pg*256,x
        .endfor
        txa                     ; tables
        asl
        asl
        asl
        sta mul8lo,x
        txa
        lsr
        lsr
        lsr
        lsr
        lsr
        sta mul8hi,x
        tya
        cmp #63
        bne +
        lda #$ff
        sta gidx,x
        lda #0
        sta tgt,x
        beq ++
+       sta gidx,x
        txa                     ; level 0-3 -> brightness 15,11,7,3
        lsr
        lsr
        lsr
        lsr
        and #$0c
        eor #$0f
        sta tgt,x
+       inx
        bne -

        jsr mktiles
        lda #$35                ; RAM under BASIC and KERNAL
        sta $01
        ldx #0
        txa
-       sta llev,x
        sta llev+LW*LH-256,x
        sta latch,x
        sta latch+LW*LH-256,x
        inx
        bne -
        stx lstate
        stx lframe
        stx fcnt
        stx late
        jsr getframe
        lda #<300               ; first logo after 6 seconds
        sta ltim
        lda #>300
        sta ltim+1
        lda #<nmi
        sta $fffa
        lda #>nmi
        sta $fffb
        lda $dd00               ; VIC bank 1
        and #$fc
        ora #2
        sta $dd00
        lda #$18                ; colours $4400, bitmap $6000
        sta $d018
        lda #$c8
        sta $d016
-       bit $d011
        bpl -
        lda #$3b
        sta $d011
        rts

vidoff  lda #$0b
        sta $d011
        lda $dd00
        ora #3
        sta $dd00
        lda #$37
        sta $01
        lda turbo
        cmp #$ff
        beq +
        sta $d031               ; speed as it was
+       rts

; glyph shapes x 16 dither masks, normal and inverted
mktiles lda #<tiles
        sta bp
        sta vp
        lda #>tiles
        sta bp+1
        lda #>itiles
        sta vp+1
        ldx #0                  ; X = level*8 + row
-       lda #<charset
        sta tp
        lda #>charset
        sta tp+1
        lda #2
        sta rowcnt
        ldy #0
-       lda (tp),y
        and dmask,x
        sta (bp),y
        lda (tp),y
        eor #$ff
        and dmask,x
        sta (vp),y
        inx                     ; next row, same level
        txa
        and #7
        bne +
        txa
        sec
        sbc #8
        tax
+       iny
        bne -
        inc tp+1
        inc bp+1
        inc vp+1
        dec rowcnt
        bne -
        txa
        clc
        adc #8
        tax
        bpl --
        rts

; ------------------------------------------------------------
;  virtual screen -> bitmap. Only cells that changed are drawn
; ------------------------------------------------------------
rpage   .macro                  ; page, number of cells (0 = 256)
        ldx #0
lp      ldy scr+\1*256,x
        lda gidx,y
        bmi keep                ; empty: keep the glyph, let it fade
        sta ghold+\1*256,x
keep    lda tgt,y
        cmp cur+\1*256,x
        bcs up
        lda cur+\1*256,x        ; darker: one step per 2 frames
        sec
        sbc decs
up      sta cur+\1*256,x
        sta lev
        lda col+\1*256,x
        asl
        asl
        asl
        asl
        sta vicscr+\1*256,x
        lda lev
        cmp dlev+\1*256,x
        bne draw
        lda ghold+\1*256,x
        cmp dgl+\1*256,x
        beq next
draw    lda lev
        sta dlev+\1*256,x
        ldy ghold+\1*256,x
        tya
        sta dgl+\1*256,x
        lda mul8lo,y
        sta tp
        lda lev
        asl
        ora mul8hi,y
        ora #>tiles
        sta tp+1
        lda mul8lo,x
        sta bp
        lda mul8hi,x
        ora #>(bitmap+\1*$800)
        sta bp+1
        ldy #7
        .rept 7
        lda (tp),y
        sta (bp),y
        dey
        .endrept
        lda (tp),y
        sta (bp),y
next    inx
        .if \2 != 0
        cpx #\2
        .endif
        beq done
        jmp lp
done
        .endmacro

render  inc fcnt
        lda fcnt
        and #1
        sta decs
        .for pg in range(4)
        .block
        #rpage pg, ((pg == 3) ? 232 : 0)
        .endblock
        .endfor
        lda lstate
        beq +
        jmp logodraw
+       rts

; ------------------------------------------------------------
;  what the logo does, once per frame
; ------------------------------------------------------------
klogo   lda lstate
        bne +
        jsr logoon
+       jmp docols

tick    lda ltim                ; Z = time is up
        bne +
        dec ltim+1
+       dec ltim
        lda ltim
        ora ltim+1
        rts

logoon  lda clkon
        beq +
        jsr clkwipe             ; the clock comes back afterwards
        lda #$ff
        sta lastmin
        inc synccnt
+       lda #1
        sta lstate
        lda #0
        sta lframe
        sta turned
        sta late
        sta ltim+1
        lda #180
        sta ltim
        inc newfr
        rts

logostep
        lda lstate
        bne +
        jsr tick
        bne logorts
        inc ltim                ; wait until the hidden text is gone
        lda msgcol
        bmi logoon
logorts rts

+       cmp #2
        beq turning
        bcs going
        lda ltim                ; appearing: where white heads pass;
        cmp #60                 ; at the end the rest follows by itself
        bcs +
        lda #1
        sta late
+       jsr tick
        bne logorts
        inc lstate
        lda #50                 ; stand still for a second
        sta ltim
        rts

turning jsr tick
        bne logorts
        lda #3                  ; 3 frames per step: 4 seconds per turn
        sta ltim
        lda turned
        bne ++
        ldx lframe
        inx
        stx lframe
        cpx #FRAMES
        bne +
        lda #100                ; full turn, stand still again
        sta ltim
        lda #0                  ; frame 64 = frame 0
        sta lframe
        lda #1
        sta turned
+       inc newfr
        rts
+       inc lstate              ; dissolve
        lda #0
        sta late
        lda #150
        sta ltim
        rts

going   lda late
        bne +
        jsr tick
        bne logorts
        inc late
        rts
+       lda alive               ; everything gone?
        bne logorts
        sta lstate
        lda #<900               ; next logo after 18 seconds
        sta ltim
        lda #>900
        sta ltim+1
        rts

newfr   .byte 0                 ; 1 = fetch a new logo frame
turned  .byte 0

; Fetch logo frame `lframe` from the REU. This takes 3 ms, so it is
; done after drawing, ready for the next frame.
getframe
        lda #0
        sta newfr
        ldx lframe
        lda #<fbuf
        sta $df02
        lda #>fbuf
        sta $df03
        lda #0
        sta $df04
        lda frlo,x
        sta $df05
        lda frhi,x
        sta $df06
        lda #<FLEN
        sta $df07
        lda #>FLEN
        sta $df08
        lda #$91                ; REU -> C64
dma     ldy #0
        sty $df09
        sty $df0a
        ldy turbo               ; DMA at 1 MHz: firmware before 3.15 can
        cpy #$ff                ; return stale data at turbo speed
        beq +
        ldy #0
        sty $d031
        sta $df01
        lda #$8f
        sta $d031
        rts
+       sta $df01
        rts

frlo    .byte <(range(FRAMES)*FPAGES)
frhi    .byte >(range(FRAMES)*FPAGES)

; ------------------------------------------------------------
;  draw the logo area: tile ^ ((tile ^ inverted) & mask)
; ------------------------------------------------------------
logodraw
        ldx #8                  ; a few glyphs change all the time
-       jsr rng
        and #15
        adc #LY                 ; carry = random, that is fine
        tay
        lda rowlo,y
        sta pgh
        lda rowhi,y
        clc
        adc #>(ghold-scr)
        sta pgh+1
        lda rhi
        and #15
        adc #LX+2
        tay
        stx rowcnt
        ldx rlo
        lda glyphs,x
        sta (pgh),y
        ldx rowcnt
        dex
        bne -

        stx alive
        lda #<fbuf
        sta mp
        lda #>fbuf
        sta mp+1
        lda #<llev
        sta pl
        lda #>llev
        sta pl+1
        lda #<latch
        sta pt
        lda #>latch
        sta pt+1
        lda #<fcol
        sta pc
        lda #>fcol
        sta pc+1
        lda #<(LY*40+LX)
        sta pgh
        sta pu
        sta ps
        sta pv
        lda #>ghold
        sta pgh+1
        lda #>cur
        sta pu+1
        lda #>vicscr
        sta ps+1
        lda #>col
        sta pv+1
        lda #<(bitmap+(LY*40+LX)*8)
        sta bp
        lda #>(bitmap+(LY*40+LX)*8)
        sta bp+1
        lda #LH
        sta rowcnt
lrow    ldx #0
lcell   txa
        tay
        lda lstate
        cmp #3
        beq fade
        lda (pt),y              ; --- show
        bne on
        lda (pv),y
        and #15
        cmp #WHITE
        beq hit
        lda late
        beq off
        jsr rng
        and #15
        bne off
hit     lda #12
        bne on2
on      cmp #1
        beq on3
        sec
        sbc #1
on2     sta (pt),y
on3     lda #15
        sta (pl),y
        bne compose

fade    lda (pt),y              ; --- dissolve
        beq off
        lda (pv),y
        and #15
        cmp #WHITE
        beq +
        lda late
        beq on3
        jsr rng
        and #15
        bne on3
+       lda #0
        sta (pt),y
off     lda (pl),y
        beq compose
        sec
        sbc decs
        sta (pl),y

compose sta lev                 ; brightness of the logo here
        ora alive
        sta alive
        lda (pu),y              ; tile of the rain
        asl
        ora #>tiles
        sta tp+1
        lda (pgh),y
        tay
        lda mul8lo,y
        sta tp
        sta vp
        lda mul8hi,y
        ora tp+1
        sta tp+1
        lda lev
        beq plain
        asl
        ora mul8hi,y
        ora #>itiles
        sta vp+1
        txa
        tay
        lda (pc),y              ; colour, 0 = no logo in this cell
        beq plain
        sta lev
        lda (pt),y
        cmp #2
        lda lev
        bcc +
        lda #WHITE*16
+       sta (ps),y
        ldy #7
        .rept 8
        lda (tp),y
        eor (vp),y
        and (mp),y
        eor (tp),y
        sta (bp),y
        dey
        .endrept
        jmp lnext
plain   ldy #7
        .rept 8
        lda (tp),y
        sta (bp),y
        dey
        .endrept
lnext   lda mp
        clc
        adc #8
        sta mp
        bcc +
        inc mp+1
        clc
+       lda bp
        adc #8
        sta bp
        bcc +
        inc bp+1
+       inx
        cpx #LW
        beq +
        jmp lcell
+       ldx #pl                 ; next row
        lda #LW
        jsr addx                ; llev, latch, colours
        ldx #pt
        jsr addx
        ldx #pc
        jsr addx
        ldx #pgh
        lda #40
        jsr addx
        ldx #pu
        jsr addx
        ldx #ps
        jsr addx
        ldx #pv
        jsr addx
        lda bp
        clc
        adc #<((40-LW)*8)
        sta bp
        lda bp+1
        adc #>((40-LW)*8)
        sta bp+1
        dec rowcnt
        beq +
        jmp lrow
+       lda newfr
        beq +
        jmp getframe
+       rts

addx    pha                     ; zero page pointer at X += A
        clc
        adc 0,x
        sta 0,x
        bcc +
        inc 1,x
+       pla
        rts

; ============================================================
;  start: turbo on, find the REU, precalculate the logo
; ============================================================
srcpix  = $4000                 ; unpacked logo, 1 byte per pixel
map     = $c000                 ; screen pixel -> logo pixel
bsp     = $02
bdp     = $04
bcp     = $06
bbits   = $08
borv    = $09
brow    = $0a
bfr     = $0b
bcc_    = $0c
bacc    = $0d                   ; 16 bits
bstep   = $0f                   ; 16 bits
btmp    = $11
bmhz    = $12
bidx    = $13

say     .macro                  ; row, column, text, length
        ldx #\4-1
-       lda \3,x
        sta tscr+(\1)*40+\2,x
        dex
        bpl -
        .endmacro

boot    lda $d031               ; Ultimate 64 turbo register?
        sta turbo
        cmp #$ff
        beq +
        lda #$8f                ; highest speed, no badlines
        sta $d031
+       jsr sigread             ; logo still in the REU?
        bne +
        rts
+       lda #0
        sta $d020
        sta $d021
        tax
-       lda #13
        .for pg in range(4)
        sta tcol+pg*256,x
        .endfor
        lda #$20
        .for pg in range(4)
        sta tscr+pg*256,x
        .endfor
        inx
        bne -
        #say 6, 7, btitle, BT1-btitle
        jsr reufind
        beq +
        #say 10, 7, bnoreu, BT2-bnoreu
        #say 12, 7, bnoreu2, BT3-bnoreu2
        jsr bwait
        pla
        pla
        jmp exit
+       jsr mhz
        #say 10, 7, bspeed, BT4-bspeed
        lda bmhz
        ldx #$2f                ; two digits
        sec
-       inx
        sbc #10
        bcs -
        adc #$3a
        sta tscr+10*40+7+6
        cpx #$30
        beq +
        stx tscr+10*40+7+5
+       #say 12, 7, breu, BT5-breu
        lda bmhz
        cmp #20
        bcs +
        #say 16, 4, bslow, BT6-bslow
        #say 18, 4, bslow2, BT7-bslow2
        #say 20, 4, bslow3, BT8-bslow3
        jsr bwait
+       #say 14, 7, bbuild, BT9-bbuild
        lda #$35                ; RAM everywhere
        sta $01
        lda #<nmi
        sta $fffa
        lda #>nmi
        sta $fffb
        jsr mklogo
        jsr sigwrite
        lda #$37
        sta $01
        rts

bwait                           ; released, then pressed
-       lda $dc01
        cmp #$ff
        bne -
        jsr bdelay
-       lda $dc01
        cmp #$ff
        beq -
bdelay  ldy #3                  ; debounce: a few frames
-       lda $d012
        cmp #RLINE
        bne -
-       lda $d012
        cmp #RLINE
        beq -
        dey
        bne --
        rts

        .enc "screen"
btitle  .text "matrix rain - ultimate 64 edition"
BT1
bnoreu  .text "no reu found (256 kb or more)"
BT2
bnoreu2 .text "enable it in the ultimate menu"
BT3
bspeed  .text "cpu:    mhz"
BT4
breu    .text "reu: ok"
BT5
bslow   .text "the turbo is off. set turbo control"
BT6
bslow2  .text "to 'u64 turbo registers', or set the"
BT7
bslow3  .text "cpu speed to 48 mhz.   press a key"
BT8
bbuild  .text "building logo"
BT9

; CPU speed in MHz: time 40000 CPU cycles with CIA 2, timer A
mhz     lda #$ff
        sta $dd04
        sta $dd05
        lda #$19                ; one shot, load, start
        sta $dd0e
        ldy #31                 ; 31 x 1284 = 39800 cycles
-       ldx #0
-       dex
        bne -
        dey
        bne --
        sty $dd0e
        lda $dd04               ; elapsed = $ffff - timer
        eor #$ff
        sta bacc
        lda $dd05
        eor #$ff
        sta bacc+1
        lsr                     ; round: + elapsed/2
        sta bstep+1
        lda bacc
        ror
        clc
        adc #<39800
        sta bstep
        lda bstep+1
        adc #>39800
        sta bstep+1
        ldx #$ff                ; divide; the sum stays below 65536
-       inx
        lda bstep
        sec
        sbc bacc
        sta bstep
        lda bstep+1
        sbc bacc+1
        sta bstep+1
        bcs -
        stx bmhz
        rts

; --- REU --------------------------------------------------------
xfer    ldy #6                  ; X = parameter block, A = command
        pha
        txa
        clc
        adc #6
        tax
-       lda xfers,x
        sta $df02,y
        dex
        dey
        bpl -
        pla
        jmp dma

;             C64          REU          length
xfers
xsig    .byte <sig,>sig,   0,$ff,SIGBANK, SIGLEN,0
xsigr   .byte <sigbuf,>sigbuf, 0,$ff,SIGBANK, SIGLEN,0
xlow    .byte <zeros,>zeros, 0,$ff,SIGBANK-2, SIGLEN,0
        .enc "none"
sig     .text "c=logo 1"
SIGLEN  = * - sig
zeros   .fill SIGLEN, 0
sigbuf  .fill SIGLEN, 0

sigwrite
        ldx #xsig-xfers
        lda #$90                ; C64 -> REU
        jmp xfer

sigread ldx #SIGLEN-1           ; Z = signature found
        lda #0
-       sta sigbuf,x
        dex
        bpl -
        ldx #xsigr-xfers
        lda #$91
        jsr xfer
        ldx #SIGLEN-1
-       lda sigbuf,x
        cmp sig,x
        bne +
        dex
        bpl -
        lda #0
+       rts

reufind jsr sigwrite            ; bank 3 must hold its data while
        ldx #xlow-xfers         ; bank 1 is overwritten
        lda #$90
        jsr xfer
        jsr sigread
        php
        ldx #xlow-xfers+3       ; not valid until the logo is there
        lda #SIGBANK
        sta xfers+1,x
        ldx #xlow-xfers
        lda #$90
        jsr xfer
        lda #SIGBANK-2
        sta xlow+4
        plp
        rts

; --- 64 frames of the turning logo --------------------------------
mklogo  lda #<logobits          ; unpack to 1 byte per pixel:
        sta bsp                 ; 0, 1 = blue, 2 = red
        lda #>logobits
        sta bsp+1
        lda #<srcpix
        sta bdp
        lda #>srcpix
        sta bdp+1
        lda #0
        sta brow
urow    ldx #0                  ; X = pixel column
ubyte   txa
        lsr
        lsr
        lsr
        tay
        lda (bsp),y
        sta bbits
-       lda #0
        asl bbits
        bcc +
        lda #1
        ldy brow
        cpy #LH*4
        bcc +
        cpx #LOGOFLAG
        bcc +
        lda #2
+       sta btmp
        txa
        tay
        lda btmp
        sta (bdp),y
        inx
        txa
        and #7
        bne -
        cpx #LW*8
        bne ubyte
        lda brow                ; the logo is symmetrical: only the top
        cmp #LH*4-1             ; half is stored, then go back up
        beq ++
        bcs up2
        lda bsp
        adc #LW                 ; carry = 0
        sta bsp
        bcc ++
        inc bsp+1
        bne ++
up2     lda bsp
        sbc #LW                 ; carry = 1
        sta bsp
        bcs +
        dec bsp+1
+
+       lda bdp
        clc
        adc #LW*8
        sta bdp
        bcc +
        inc bdp+1
+       inc brow
        lda brow
        cmp #LH*8
        bne urow

        lda #0
        sta bfr
mframe  lda bfr                 ; show progress
        lsr
        lsr
        tax
        lda #$2e
        sta tscr+14*40+7+14,x
        ldx bfr
        lda steplo,x            ; map: which logo pixel for each column
        sta bstep
        lsr
        sta btmp
        lda stephi,x
        sta bstep+1
        lsr
        sta bacc+1
        lda btmp
        bcc +
        ora #$80
+       sta bacc
        ldx #0                  ; X = distance from the centre
mmap    ldy #0                  ; column 0 is always empty
        sty borv
        lda bacc+1
        cmp #LW*4
        bcs mstore
        ldy bfr                 ; front or back?
        cpy #FRAMES/4+1
        bcc +
        cpy #FRAMES*3/4
        bcs +
        eor #$ff                ; back: mirrored
        sec
        adc #LW*4-1
        tay
        lda bacc+1
        clc
        adc #LW*4
        sta borv
        bne mstore
+       eor #$ff
        sec
        adc #LW*4-1
        sta borv
        lda bacc+1
        clc
        adc #LW*4
        tay
mstore  tya
        sta map+LW*4,x          ; right half
        txa
        eor #$ff
        clc
        adc #LW*4
        tay
        lda borv
        sta map,y               ; left half
        lda bacc
        clc
        adc bstep
        sta bacc
        lda bacc+1
        adc bstep+1
        bcc +
        lda #$ff
+       sta bacc+1
        inx
        cpx #LW*4
        bne mmap

        ldx #0                  ; clear the colours
        txa
-       sta fcol,x
        sta fcol+LW*LH-256,x
        inx
        bne -
        lda #<srcpix
        sta bsp
        lda #>srcpix
        sta bsp+1
        lda #<fbuf
        sta bdp
        lda #>fbuf
        sta bdp+1
        lda #<fcol
        sta bcp
        lda #>fcol
        sta bcp+1
        lda #0
        sta brow
mrow    ldx #0
        stx bcc_
mbyte   lda #0
        sta borv
        .rept 8
        ldy map,x
        lda (bsp),y
        cmp #1                  ; carry = pixel set
        rol bbits
        ora borv
        sta borv
        inx
        .endrept
        ldy bcc_
        ora (bcp),y
        sta (bcp),y
        tya
        asl
        asl
        asl
        tay
        lda bbits
        sta (bdp),y
        inc bcc_
        cpx #LW*8
        beq +
        jmp mbyte
+
        lda bsp
        clc
        adc #LW*8
        sta bsp
        bcc +
        inc bsp+1
+       inc bdp
        inc brow
        lda brow
        and #7
        beq +
        jmp mrow
+       lda bdp                 ; next row of cells: + 160 - 8
        clc
        adc #LW*8-8
        sta bdp
        bcc +
        inc bdp+1
+       lda bcp
        clc
        adc #LW
        sta bcp
        bcc +
        inc bcp+1
+       lda brow
        cmp #LH*8
        beq +
        jmp mrow
+

        ldx #0                  ; bits -> colours
-       ldy fcol,x
        lda colours,y
        sta fcol,x
        inx
        bne -
-       ldy fcol+256,x
        lda colours,y
        sta fcol+256,x
        inx
        cpx #LW*LH-256
        bne -

        ldx bfr                 ; store in the REU
        lda #<fbuf
        sta $df02
        lda #>fbuf
        sta $df03
        lda #0
        sta $df04
        lda frlo,x
        sta $df05
        lda frhi,x
        sta $df06
        lda #<FLEN
        sta $df07
        lda #>FLEN
        sta $df08
        lda #$90
        jsr dma
        inc bfr
        lda bfr
        cmp #FRAMES
        beq +
        jmp mframe
+       rts

colours .byte 0,BLUE,RED,RED
turbo   .byte $ff               ; $d031 as we found it, $ff = none

; 256/|cos(2*pi*n/64)|, limited so that the edge stays visible
stepv   = (256, 257, 261, 268, 277, 290, 308, 331, 362, 404, 461, 543, 669, 882, 1312, 2612, 5120, 2612, 1312, 882, 669, 543, 461, 404, 362, 331, 308, 290, 277, 268, 261, 257, 256, 257, 261, 268, 277, 290, 308, 331, 362, 404, 461, 543, 669, 882, 1312, 2612, 5120, 2612, 1312, 882, 669, 543, 461, 404, 362, 331, 308, 290, 277, 268, 261, 257)
steplo  .byte <stepv
stephi  .byte >stepv

logobits
        .binary "logo.bin"
        .include "dither.asm"
