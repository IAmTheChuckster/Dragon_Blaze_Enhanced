! Coin magnet and kill-chain score multiplier for Dragon Blaze.
! Assembled with sh-elf-as --isa=sh2 -big, linked to run from ROM at 0x32520.

        .equ RANGE,     80              ! pull radius in pixels around the rider
        .equ PULL,      9               ! pixels per frame
        .equ MAXMULT,   64
        .equ WINDOW,    60              ! frames to get the next kill (1 s)
        .equ XOFF,      -92             ! multiplier position from the score's
        .equ SCORE_Y,   0x12e           ! HUD y of the score (counts up from the bottom)
        .equ DROP,      54              ! multiplier: this far below the score
        .equ COIN_DROP, 34              ! coin counter: between lives and multiplier
        .equ COIN_X2,   158             ! 2P coin counter
        .equ COIN_NUM,  24              ! right edge of a 1-digit number
        .equ DIGIT_W,   8
        .equ COINS,     0x060FFE40      ! per player: u32 coins, last score, stage
        .equ P2_RIGHT,  218             ! right edge of the 2P multiplier
        .equ ADVANCE,   12              ! glyph spacing
        .equ KILL_R,    30              ! bullets this close to a dying enemy cancel
        .equ CHAIN_R,   24              ! ...and any this close to a cancelled bullet
        .equ MAXLIVES,  5               ! the HUD has room for 4 spare-life icons
        .equ BUDGET,    6               ! chain links processed per call

        .section .text
        .global per_frame
        .global on_kill
        .global hud

! ---------------------------------------------------------------------------
! Called once per frame for each player, r4 = player.  Continues into the
! game routine this call replaced.
per_frame:
        mov.l   r4,@-r15
        sts.l   pr,@-r15
        mov.l   a_cascade,r1
        jsr     @r1
        nop
        mov.l   a_extend,r1
        jsr     @r1
        mov.l   @(4,r15),r4             ! the player (cascade changes r4)
        lds.l   @r15+,pr
        mov.l   @r15,r4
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
        mov.l   r4,@-r15
        mov.l   r5,@-r15
        mov.l   r6,@-r15
        mov     #0x30,r0
        mov.w   @(r0,r4),r5             ! enemy X
        mov     #0x32,r0
        mov.w   @(r0,r4),r6             ! enemy Y
        mov     r5,r4
        mov     r6,r5
        mov.w   kill_r2,r6
        mov.l   a_push,r0
        jsr     @r0
        nop
        mov.l   @r15+,r6
        mov.l   @r15+,r5
        mov.l   @r15+,r4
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

        mov.l   a_coin_hud,r1
        jsr     @r1
        nop

        mov.l   state,r1
        mov.l   p1,r2
        cmp/eq  r2,r14
        bt      1f
        add     #4,r1
1:      mov.w   @r1,r9                  ! r9 = multiplier
        mov     #2,r0
        cmp/ge  r0,r9
        bf      hud_done
        mov.l   p1,r2
        cmp/eq  r2,r14
        bf      8f
        bra     9f
        add     #XOFF,r8                ! 1P: r8 = glyph X, under the lives
8:      mov.w   p2_x1,r8                ! 2P: mirrored, against the right edge
        mov     #10,r0
        cmp/ge  r0,r9
        bf      9f
        add     #-ADVANCE,r8            ! two digits start further left
9:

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
finish:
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
p2_x1:    .word P2_RIGHT - 2 * ADVANCE
range2:   .word RANGE * RANGE
kill_r2:  .word KILL_R * KILL_R
mult_y:   .word SCORE_Y - DROP

        .align 2
times_glyph:                            ! the font's multiply sign, tile 0x90ad
        .word 0x0000, 0x0400, 0x1000, 0x0000, 0x0000, 0x90ad
        .align 2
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
a_cascade: .long cascade
a_push:    .long push
a_extend:  .long extend
a_coin_hud: .long coin_hud

! ---------------------------------------------------------------------------
! Bullet cancels.  A queue holds circles (x, y, radius squared); every enemy
! bullet inside one becomes a gold coin and queues a circle of its own.

! r4 = x, r5 = y, r6 = radius squared.  Uses r0-r3.  Drops it if full.
push:
        mov.l   q_state,r1              ! u16 head, u16 tail
        mov.w   @(2,r1),r0
        and     #127,r0
        mov     r0,r2                   ! r2 = tail
        add     #1,r0
        and     #127,r0
        mov     r0,r3                   ! r3 = next tail
        mov.w   @r1,r0
        and     #127,r0
        cmp/eq  r0,r3
        bt      8f
        mov     r3,r0
        mov.w   r0,@(2,r1)
        shll2   r2
        shll    r2
        mov.l   queue,r1
        add     r2,r1
        mov.w   r4,@r1
        mov     r5,r0
        mov.w   r0,@(2,r1)
        mov     r6,r0
        mov.w   r0,@(4,r1)
8:      rts
        nop

cascade:
        sts.l   pr,@-r15
        mov.l   r8,@-r15
        mov.l   r9,@-r15
        mov.l   r10,@-r15
        mov.l   r11,@-r15
        mov.l   r12,@-r15
        mov.l   r13,@-r15
        mov.l   r14,@-r15
        mov     #BUDGET,r14
circle: mov.l   q_state,r1
        mov.w   @r1,r0
        and     #127,r0
        mov     r0,r2                   ! r2 = head
        mov.w   @(2,r1),r0
        and     #127,r0
        cmp/eq  r0,r2
        bt      empty
        mov     r2,r0
        add     #1,r0
        and     #127,r0
        mov.w   r0,@r1
        shll2   r2
        shll    r2
        mov.l   queue,r1
        add     r2,r1
        mov.w   @r1+,r8                 ! r8 = x
        mov.w   @r1+,r9                 ! r9 = y
        mov.w   @r1,r10                 ! r10 = radius squared
        mov.l   b_count,r11
        mov.w   @r11,r11                ! r11 = bullets left
        mov.l   b_list,r12              ! r12 = their indices
bullet: cmp/pl  r11
        bf      circle_done
        add     #-1,r11
        mov.w   @r12+,r1
        mov     #84,r2
        muls.w  r2,r1
        sts     macl,r13
        mov.l   bullets,r1
        add     r1,r13                  ! r13 = bullet
        mov     #76,r0
        mov.w   @(r0,r13),r1            ! already being removed
        tst     r1,r1
        bf      bullet
        mov.w   @(4,r13),r0
        sub     r8,r0
        muls.w  r0,r0
        sts     macl,r1
        mov.w   @(8,r13),r0
        sub     r9,r0
        muls.w  r0,r0
        sts     macl,r0
        add     r1,r0
        cmp/gt  r10,r0
        bt      bullet
        mov     #76,r0
        mov     #1,r1
        mov.w   r1,@(r0,r13)            ! the game removes it
        mov.w   @(4,r13),r0
        mov     r0,r4
        mov.w   @(8,r13),r0
        mov     r0,r5
        mov.w   chain_r2,r6
        bsr     push
        nop
        mov     #0,r0
        mov.l   r0,@-r15
        mov.w   @(4,r13),r0
        mov     r0,r5
        mov.w   @(8,r13),r0
        mov     r0,r6
        mov.l   gold_coin,r4
        mov.l   spawn_item,r1
        jsr     @r1
        mov     #0,r7
        bra     bullet
        add     #4,r15
circle_done:
        dt      r14
        bf      circle
empty:
        mov.l   @r15+,r14
        mov.l   @r15+,r13
        mov.l   @r15+,r12
        mov.l   @r15+,r11
        mov.l   @r15+,r10
        mov.l   @r15+,r9
        mov.l   @r15+,r8
        lds.l   @r15+,pr
        rts
        nop

chain_r2:   .word CHAIN_R * CHAIN_R
        .align 2
q_state:    .long 0x060FFE20
queue:      .long 0x060FF000            ! 128 circles of 8 bytes
b_count:    .long 0x06070ED4
b_list:     .long 0x06070BD4
bullets:    .long 0x06068DD4
gold_coin:  .long 0x0009CFA0            ! item descriptor: gold coin (200)
spawn_item: .long 0x06020988

! ---------------------------------------------------------------------------
! An extra life every 500,000 points.  r4 = player.
extend:
        mov     #60,r0
        mov.w   @(r0,r4),r1             ! r1 = lives
        cmp/pl  r1
        bf      4f                      ! not in the game
        mov.l   e_state,r2              ! per player: score of the next life
        mov.l   e_p1,r3
        cmp/eq  r3,r4
        bt      1f
        add     #4,r2
1:      mov     #64,r0
        mov.l   @(r0,r4),r3             ! r3 = score
        mov.l   @r2,r5                  ! r5 = next
        mov.l   e_step,r6
        mov     r3,r0
        add     r6,r0
        cmp/hs  r5,r0                   ! score fell (new game) or not set?
        bf      2f
        tst     r5,r5
        bt      2f
        cmp/hs  r5,r3                   ! reached it?
        bf      4f
        add     r6,r5
        mov.l   r5,@r2
        mov     #MAXLIVES,r0
        cmp/ge  r0,r1
        bt      4f
        add     #1,r1
        mov     #60,r0
        rts
        mov.w   r1,@(r0,r4)
2:      mov     #0,r5                   ! start again from the current score
3:      add     r6,r5
        cmp/hs  r5,r3
        bt      3b
        mov.l   r5,@r2
4:      rts
        nop

        .align 2
e_state:    .long 0x060FFE28
e_p1:       .long 0x06070EF4
e_step:     .long 500000

! ---------------------------------------------------------------------------
! Coin counter.  Called from hud: r14 = player, r8 = score X.
! When the stage number changes (the boss is dead) the total joins the score.
coin_hud:
        sts.l   pr,@-r15
        mov.l   h_coins,r11             ! r11 = this player's coin state
        mov     r8,r10
        add     #XOFF,r10               ! r10 = X, under the 1P lives
        mov.l   h_p1,r2
        cmp/eq  r2,r14
        bt      1f
        add     #12,r11
        mov     #0,r10
        add     #75,r10
        add     #COIN_X2 - 75,r10
1:      mov     #64,r0
        mov.l   @(r0,r14),r9            ! r9 = score
        mov.l   @(4,r11),r2
        cmp/hs  r2,r9                   ! score fell: new game or continue
        bt      2f
        mov     #0,r0
        mov.l   r0,@r11
2:      mov.l   h_stage,r2
        mov.b   @r2,r2
        mov.l   @(8,r11),r0
        cmp/eq  r2,r0
        bt      3f
        mov.l   r2,@(8,r11)
        mov.l   @r11,r0
        add     r0,r9                   ! pay out
        mov     #64,r0
        mov.l   r9,@(r0,r14)
        mov     #0,r0
        mov.l   r0,@r11
3:      mov.l   r9,@(4,r11)

        mova    coin_glyph,r0
        mov     r0,r4
        mov     r10,r5
        mov.w   coin_y,r6
        mov     #0,r7
        mov     #2,r0
        mov.l   r0,@-r15                ! priority
        mov.l   h_sprite,r1
        jsr     @r1
        nop
        add     #4,r15

        mov.l   @r11,r4
        mov     r10,r5                  ! the game draws numbers up to a right edge:
        add     #COIN_NUM,r5            ! move it along one digit width per digit
        mov     #10,r1
        mov     #10,r2
5:      cmp/hs  r1,r4
        bf      6f
        add     #DIGIT_W,r5
        mul.l   r2,r1
        bra     5b
        sts     macl,r1
6:
        mov.w   coin_y,r6
        mov.l   h_number,r1
        jsr     @r1
        mov     #0,r7
        lds.l   @r15+,pr
        rts
        nop

coin_y:     .word SCORE_Y - COIN_DROP
        .align 2
coin_glyph: .word 0x0000, 0x0400, 0x1000, 0x0000, 0x0000, 0x914B   ! a gold coin
h_coins:    .long COINS
h_p1:       .long 0x06070EF4
h_stage:    .long 0x060669C2
h_sprite:   .long 0x0600FE22
h_number:   .long 0x0600F91E

! ---------------------------------------------------------------------------
! A coin was picked up: r12 = its value (silver 100, gold 200), r14 = player.
! Replaces the game's call to play the pickup sound (r9), then does it.
        .section .low,"ax"
coin_get:
        mov.l   g_coins,r3
        mov.l   g_p1,r2
        cmp/eq  r2,r14
        bt      1f
        add     #12,r3
1:      mov.l   @r3,r2
        add     r12,r2
        mov.l   r2,@r3
        mov     #100,r2
        cmp/eq  r2,r12
        bf/s    2f
        mov     #64,r4                  ! gold sound
        mov     #65,r4                  ! silver sound
2:      jmp     @r9
        nop
        .align 2
g_coins:    .long COINS
g_p1:       .long 0x06070EF4
