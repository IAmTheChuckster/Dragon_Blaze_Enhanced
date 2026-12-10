! Coin magnet and kill-chain score multiplier for Dragon Blaze.
! Assembled with sh-elf-as --isa=sh2 -big, linked to run from ROM at 0x32600.

        .equ RANGE,     40              ! pull radius in pixels around the rider
        .equ PULL,      9               ! pixels per frame
        .equ MAXMULT,   64
        .equ WINDOW,    60              ! frames to get the next kill (1 s)
        .equ XOFF,      -92             ! multiplier position from the score's
        .equ SCORE_Y,   0x12e           ! HUD y of the score (counts up from the bottom)
        .equ DROP,      36              ! pixels below the score
        .equ ADVANCE,   12              ! glyph spacing

        .section .text
        .global per_frame
        .global on_kill
        .global hud

! ---------------------------------------------------------------------------
! Called once per frame for each player, r4 = player.  Continues into the
! game routine this call replaced.
per_frame:
        mov.l   r4,@-r15
        mov.l   r8,@-r15
        mov.l   r9,@-r15
        mov.l   r10,@-r15
        mov.l   r11,@-r15

        ! --- multiplier timer
        mov.l   state,r1
        mov.l   p1,r2
        cmp/eq  r2,r4
        bt      1f
        add     #4,r1
1:      mov.w   @(2,r1),r0              ! timer
        tst     r0,r0
        bt      magnet
        add     #-1,r0
        mov.w   r0,@(2,r1)
        tst     r0,r0
        bf      magnet
        mov     #0,r0
        mov.w   r0,@r1                  ! chain broken

        ! --- coin magnet
magnet:
        mov     #60,r0
        mov.w   @(r0,r4),r1             ! player in the game?
        cmp/pl  r1
        bf      done
        mov     #126,r0
        mov.w   @(r0,r4),r0             ! player able to collect?
        tst     #0x20,r0
        bf      done
        mov.l   count,r8
        mov.w   @r8,r8                  ! r8 = active items
        mov.l   list,r9                 ! r9 = their indices
next:
        cmp/pl  r8
        bf      done
        add     #-1,r8
        mov.w   @r9+,r1
        mov     #92,r2
        muls.w  r2,r1
        sts     macl,r10
        mov.l   items,r1
        add     r1,r10                  ! r10 = item
        mov     #0x3a,r0
        mov.w   @(r0,r10),r1            ! already collected
        tst     r1,r1
        bf      next
        mov     #0x44,r0
        mov.w   @(r0,r10),r1            ! inactive
        tst     r1,r1
        bf      next
        mov     #0x3c,r0
        mov.w   @(r0,r10),r0
        and     #15,r0                  ! types 3 and 4 are coins
        cmp/eq  #3,r0
        bt      coin
        cmp/eq  #4,r0
        bf      next
coin:
        mov.w   @(4,r4),r0              ! rider X
        mov     r0,r1
        mov.w   @(4,r10),r0
        sub     r0,r1                   ! r1 = dx
        mov.w   @(8,r4),r0
        mov     r0,r2
        mov.w   @(8,r10),r0
        sub     r0,r2                   ! r2 = dy
        muls.w  r1,r1
        sts     macl,r3
        muls.w  r2,r2
        sts     macl,r11
        add     r11,r3                  ! r3 = distance squared
        mov.w   range2,r11
        cmp/gt  r11,r3
        bt      next
        mov     #PULL,r3
        neg     r3,r11
        cmp/gt  r3,r1
        bf      2f
        mov     r3,r1
2:      cmp/ge  r11,r1
        bt      3f
        mov     r11,r1
3:      cmp/gt  r3,r2
        bf      4f
        mov     r3,r2
4:      cmp/ge  r11,r2
        bt      5f
        mov     r11,r2
5:      shll16  r1
        shll16  r2
        mov.l   @(4,r10),r0
        add     r1,r0
        mov.l   r0,@(4,r10)
        mov.l   @(8,r10),r0
        add     r2,r0
        mov.l   r0,@(8,r10)
        bra     next
        nop
done:
        mov.l   @r15+,r11
        mov.l   @r15+,r10
        mov.l   @r15+,r9
        mov.l   @r15+,r8
        mov.l   replaced,r1
        jmp     @r1
        mov.l   @r15+,r4

! ---------------------------------------------------------------------------
! Replaces the "add kill points to score" instructions.
! In: r0 * r3 = points, r1 = score address, r5 = player number.
on_kill:
        mul.l   r3,r0
        sts     macl,r3                 ! r3 = points
        mov     r5,r2
        shll2   r2
        mov.l   state,r0
        add     r0,r2                   ! r2 = this player's multiplier
        mov.w   @(2,r2),r0
        tst     r0,r0
        bt      first
        mov.w   @r2,r0
        cmp/eq  #MAXMULT,r0
        bt      keep
        add     #1,r0
        bra     keep
        nop
first:  mov     #1,r0
keep:   mov.w   r0,@r2
        mul.l   r0,r3
        sts     macl,r3
        mov     #WINDOW,r0
        mov.w   r0,@(2,r2)
        mov.l   @r1,r0
        add     r0,r3
        mov.l   r3,@r1
        mov.l   resume,r2
        jmp     @r2
        nop

! ---------------------------------------------------------------------------
! Replaces the HUD's call that draws a player's score: draws the score, then
! the multiplier at a fixed offset from it, so both move together.
! In: r14 = player, @r15 and @(8,r15) locate the score's X position.
hud:
        mov.l   @r15,r1
        mov.l   @(8,r15),r2
        add     r1,r2
        mov.w   @(4,r2),r0              ! r0 = score X
        sts.l   pr,@-r15
        mov.l   r8,@-r15
        mov.l   r9,@-r15
        mov.l   r10,@-r15
        mov.l   r11,@-r15
        mov     r0,r8                   ! r8 = score X

        mov     r8,r5
        mov     #64,r0
        mov.l   @(r0,r14),r4
        mov.w   score_y,r6
        mov.l   draw_score,r1
        jsr     @r1
        mov     #0,r7

        mov.l   state,r1
        mov.l   p1,r2
        cmp/eq  r2,r14
        bt      1f
        add     #4,r1
1:      mov.w   @r1,r9                  ! r9 = multiplier
        mov     #2,r0
        cmp/ge  r0,r9
        bf      hud_done
        add     #XOFF,r8                ! r8 = glyph X

        mova    times_glyph,r0
        bsr     glyph
        mov     r0,r4

        mov     #0,r10                  ! r10 = tens
2:      mov     #10,r0
        cmp/ge  r0,r9
        bf      3f
        add     #-10,r9
        bra     2b
        add     #1,r10
3:      tst     r10,r10
        bt      4f
        bsr     digit
        mov     r10,r4
4:      bsr     digit
        mov     r9,r4

hud_done:
        mov.l   @r15+,r11
        mov.l   @r15+,r10
        mov.l   @r15+,r9
        mov.l   @r15+,r8
        lds.l   @r15+,pr
        rts
        nop

! r4 = digit 0-9: draw it in the "Continue?" countdown font
digit:
        mov     #12,r0
        muls.w  r0,r4
        sts     macl,r4
        mov.l   digits,r0
        add     r0,r4
! r4 = sprite record: draw at r8, then advance r8
glyph:
        sts.l   pr,@-r15
        mov     r8,r5
        mov.w   mult_y,r6
        mov     #0,r7
        mov     #2,r0
        mov.l   r0,@-r15                ! priority
        mov.l   draw_sprite,r1
        jsr     @r1
        nop
        add     #4,r15
        lds.l   @r15+,pr
        rts
        add     #ADVANCE,r8

score_y:  .word SCORE_Y
range2:   .word RANGE * RANGE
mult_y:   .word SCORE_Y - DROP

        .align 2
times_glyph:                            ! the font's multiply sign, tile 0x90ad
        .word 0x0000, 0x0400, 0x1000, 0x0000, 0x0000, 0x90ad
digits:      .long 0x0006A34C           ! 12-byte records for 0-9
draw_score:  .long 0x0600F91E
draw_sprite: .long 0x0600FE22
        .align 2
state:    .long 0x060FFE10              ! per player: u16 multiplier, u16 timer
p1:       .long 0x06070EF4
count:    .long 0x06082844
list:     .long 0x06082644
items:    .long 0x06071558
replaced: .long 0x06011964
resume:   .long 0x06009382
