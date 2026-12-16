! Coin magnet and kill-chain score multiplier for Dragon Blaze.
! Assembled with sh-elf-as --isa=sh2 -big, linked to run from ROM at 0x32520.

        .equ RANGE,     80              ! pull radius in pixels around the rider
        .equ PULL,      9               ! pixels per frame
        .equ MAXMULT,   0x7FFF          ! 32767: no practical limit
        .equ WINDOW,    60              ! frames to get the next kill (1 s)
        .equ XOFF,      -92             ! multiplier position from the score's
        .equ SCORE_Y,   0x12e           ! HUD y of the score (counts up from the bottom)
        .equ DROP,      54              ! multiplier: this far below the score
        .equ COIN_DROP, 34              ! coin counter: between lives and multiplier
        .equ COIN_X2,   198             ! 2P coin counter: its last digit sits at the right edge
        .equ COIN_NUM,  12              ! where a 1-digit number sits
        .equ DIGIT_W,   8
        .equ SHOW,      120             ! frames the BONUS banner stays up (2 s)
        .equ B_X,       85              ! "BONUS" left edge: 5 letters, 11 apart,
        .equ B_Y,       190             !   centred on the 224-pixel screen
        .equ B_NUM_Y,   168
        .equ B_TECH_Y,  150             ! under the game's "Technical Bonus!" banner
        .equ COINS,     0x060FFE40      ! per player, 24 bytes (see coin_hud)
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
        bra     next
        mov.l   r0,@(8,r10)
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
        mov.l   r1,@-r15                ! r1 is the score address: keep it
        mov.w   max_mult,r1
        cmp/eq  r1,r0
        mov.l   @r15+,r1
        bt      keep
        bra     keep
        add     #1,r0
first:  mov     #1,r0
keep:   mov.w   r0,@r2
        mul.l   r0,r3
        sts     macl,r3
        mov     #WINDOW,r0
        mov.w   r0,@(2,r2)
        mov.l   @r1,r0
        add     r0,r3
        mov.l   r3,@r1
        mov.l   a_bossk,r2              ! was it a boss or its core? (keeps r4, r5)
        jsr     @r2
        nop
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
        mov.l   resume,r2
        jmp     @r2
        mov.l   @r15+,r4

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
        mov     #0,r10                  ! split it into digits, last digit first,
        mov     r9,r2                   ! onto the stack; r10 counts them
2:      mov     #0,r3
3:      mov     #10,r0
        cmp/ge  r0,r2
        bf      4f
        add     #-10,r2
        bra     3b
        add     #1,r3
4:      mov.l   r2,@-r15
        add     #1,r10
        mov     r3,r2
        tst     r3,r3
        bf      2b
        mov.l   p1,r2
        cmp/eq  r2,r14
        bf      8f
        bra     9f
        add     #XOFF,r8                ! 1P: r8 = glyph X, under the lives
8:      mov.w   p2_right,r8             ! 2P: mirrored, against the right edge
        mov     r10,r3
        add     #1,r3                   ! the glyph and each digit take a slot
7:      add     #-ADVANCE,r8
        dt      r3
        bf      7b
9:
        mova    times_glyph,r0
        bsr     glyph
        mov     r0,r4
5:      bsr     digit
        mov.l   @r15+,r4
        dt      r10
        bf      5b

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
p2_right: .word P2_RIGHT
range2:   .word RANGE * RANGE
kill_r2:  .word KILL_R * KILL_R
mult_y:   .word SCORE_Y - DROP
max_mult: .word MAXMULT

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
a_bossk:   .long bossk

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
        mov.w   chain_r2,r6
        bsr     push
        mov     r0,r5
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
! An extra life every 500,000 points, with the chime.  r4 = player.  The game
! has a score extend of its own which ignores the limit, so lives are also held
! at MAXLIVES here: a fifth spare icon would be drawn on the 2P side.
extend:
        mov     #60,r0
        mov.w   @(r0,r4),r1             ! r1 = lives
        cmp/pl  r1
        bf      4f                      ! not in the game
        mov     #MAXLIVES,r0
        cmp/gt  r0,r1
        bf      5f
        mov     r0,r1
        mov     #60,r0
        mov.w   r1,@(r0,r4)
5:      mov.l   e_state,r2              ! per player: score of the next life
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
        mov.w   r1,@(r0,r4)
        mov.l   e_sound,r1
        jmp     @r1                     ! play the chime
        mov     #114,r4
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
e_sound:    .long 0x0602A5B0

! ---------------------------------------------------------------------------
! Coin counter.  Called from hud: r14 = player, r8 = score X.
! State per player (24 bytes): coins, last score, flags (1 = a boss just died,
! 2 = its core was hit: Technical Bonus), banner total, banner frames, banner kind.
coin_hud:
        sts.l   pr,@-r15
        mov.l   h_coins,r11             ! r11 = this player's coin state
        mov     r8,r10
        add     #XOFF,r10               ! r10 = X, under the 1P lives
        mov.l   h_p1,r2
        cmp/eq  r2,r14
        bt      1f
        add     #24,r11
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
        mov.l   r0,@(8,r11)
2:      mov.l   a_pay,r1
        jsr     @r1
        nop
        mov.l   r9,@(4,r11)

        mov.l   @r11,r4
        mov     r10,r5
        add     #COIN_NUM,r5
        mov.w   coin_y,r6
        mov     #DIGIT_W,r3             ! 1P grows rightwards, 2P stays against the edge
        mov.l   h_p1,r2
        cmp/eq  r2,r14
        bt      6f
        mov     #0,r3
6:      mov.l   a_num,r1
        jsr     @r1
        nop

        mov.l   @(16,r11),r0            ! banner frames left
        tst     r0,r0
        bt      7f
        add     #-1,r0
        mov.l   r0,@(16,r11)
        mov.l   @(12,r11),r4
        mov.l   @(20,r11),r5
        mov.l   a_banner,r1
        jsr     @r1
        nop
7:      lds.l   @r15+,pr
        rts
        nop

! The boss is dead (flag 1): pay the coins into the score and start the banner.
! A Technical Bonus (flag 2, the core was hit) pays double.  r9 = score, r11 = state.
pay:
        mov.l   @(8,r11),r0
        tst     #1,r0
        bt      9f
        shlr    r0
        and     #1,r0                   ! 1 for a Technical Bonus
        mov.l   r0,@(20,r11)
        mov.l   @r11,r2                 ! coins
        tst     r2,r2
        bt      8f
        mov.l   r2,@(12,r11)            ! the banner shows the plain total
        mov     #SHOW,r1
        mov.l   r1,@(16,r11)
        tst     r0,r0
        bt      7f
        shll    r2
7:      add     r2,r9
        mov     #64,r0
        mov.l   r9,@(r0,r14)
        mov     #0,r0
        mov.l   r0,@r11
8:      mov     #0,r0
        mov.l   r0,@(8,r11)
9:      rts
        nop

coin_y:     .word SCORE_Y - COIN_DROP
        .align 2
h_coins:    .long COINS
h_p1:       .long 0x06070EF4
a_banner:   .long banner
a_pay:      .long pay
a_num:      .long num

! ---------------------------------------------------------------------------
! Everything below lives in gaps of the ROM that the game never reads.

! A coin was picked up: r12 = its value (silver 100, gold 200), r14 = player.
! The game reaches this through a 16-bit literal, so the stub at 0x360 jumps here.
! It replaces the game's call to play the pickup sound (r9), and then makes it.
! ---------------------------------------------------------------------------
! Build date and number on the start-up monitor screen (both languages).  It
! takes the place of "mov.b @r3,r2 / extu.b r2,r2" in that screen's frame loop,
! so it ends by doing them.  r14 = the game's text printer (string, x, y).
        .align 2
info:
        sts.l   pr,@-r15
        mov.l   i_str,r4
        mov     #44,r5
        jsr     @r14
        mov     #112,r6
        mov.l   i_flag,r1
        mov.b   @r1,r2
        lds.l   @r15+,pr
        rts
        extu.b  r2,r2
        .align 2
i_str:      .long str_build
i_flag:     .long 0x06066788

        .section .low,"ax"
coin_stub:
        mov.l   g_real,r3
        jmp     @r3
        nop
        .align 2
g_real:     .long coin_get
! Draws glyph r0 of the Gothic font ('A' = 0x41 is tile 0x9170) at x = r10,
! y = r11, then moves x on by 11.
put:
        sts.l   pr,@-r15
        mov.w   p_base,r1
        add     r1,r0
        extu.w  r0,r0
        add     #-12,r15                ! build a sprite record on the stack
        mov.l   r0,@(8,r15)
        mov.l   p_rec0,r1
        mov.l   r1,@r15
        mov.l   p_rec1,r1
        mov.l   r1,@(4,r15)
        mov     r15,r4
        mov     r10,r5
        mov     r11,r6
        mov     #0,r7
        mov     #2,r0
        mov.l   r0,@-r15                ! priority
        mov.l   p_sprite,r1
        jsr     @r1
        nop
        add     #16,r15
        lds.l   @r15+,pr
        rts
        add     #11,r10

! Draws the string at r9 from x = r10, y = r11 (spaces only move x on).
text:
        sts.l   pr,@-r15
1:      mov.b   @r9+,r0
        tst     r0,r0
        bt      3f
        cmp/eq  #32,r0
        bt      2f
        mov.l   t_put,r1
        jsr     @r1
        nop
        bra     1b
        nop
2:      bra     1b
        add     #11,r10
3:      lds.l   @r15+,pr
        rts
        nop
        .align 2
t_put:      .long put
! The game just gave a player the Technical Bonus (30000 for hitting the boss
! core).  This replaces three instructions of that routine (mov #64,r0 /
! mov.l @(r0,r14),r2 / cmp/gt r6,r2); r5 = player, r14 = player.  The boss is
! destroyed, so both players' coins are paid now and this player's pay double.
techb:
        mov.l   k_state2,r1
        mov.l   @r1,r0
        or      #1,r0
        mov.l   r0,@r1
        mov.l   @(24,r1),r0
        or      #1,r0
        mov.l   r0,@(24,r1)
        tst     r5,r5
        bt      1f
        add     #24,r1
1:      mov.l   @r1,r0
        or      #2,r0
        mov.l   r0,@r1
        mov     #64,r0
        mov.l   @(r0,r14),r2
        rts
        cmp/gt  r6,r2
        .align 2
k_state2:   .long COINS + 8

p_base:     .word 0x9170 - 'A'
        .align 2
p_rec0:     .long 0x00000400
p_rec1:     .long 0x10000000
p_sprite:   .long 0x0600FE22

        .section .ext,"ax"
! The banner when a boss dies: "BONUS" and the coin total in the middle of the
! screen.  After a Technical Bonus the game shows its own banner, so this is just
! the total and "X2" under it.
! r4 = total, r5 = 1 for a Technical Bonus, r14 = player (2P sits 48 pixels lower).
banner:
        sts.l   pr,@-r15
        mov.l   r5,@-r15
        mov.l   b_p1,r2
        mov     r14,r0
        sub     r2,r0
        shlr2   r0
        shlr2   r0                      ! 0 for 1P, 48 for 2P
        mov.l   r0,@-r15
        mov.l   r4,@-r15                ! stack: total, y offset, kind
        mov.w   b_ty,r11
        tst     r5,r5
        bf      1f
        mov.w   b_y,r11
        sub     r0,r11                  ! r11 = y of "BONUS"
        mov.l   a_str,r9
        mov     #B_X,r10
        mov.l   a_text,r1
        jsr     @r1
        nop
        mov.w   b_ny,r11
1:      mov.l   @(4,r15),r0
        sub     r0,r11                  ! r11 = y of the number line
        mov.l   @r15,r2                 ! the total
        mov.l   @(8,r15),r10
        add     r10,r10                 ! r10 = 2 extra glyphs for "X2"
        mov.l   b_div,r1
        mov     #0,r9                   ! r9 = digits; pushed last one first
2:      dmulu.l r1,r2
        sts     mach,r3
        shlr2   r3
        shlr    r3                      ! r3 = r2 / 10
        mov     r3,r0
        shll2   r0
        add     r3,r0
        shll    r0
        sub     r0,r2                   ! r2 = last digit
        mov.l   r2,@-r15
        add     #1,r9
        mov     r3,r2
        tst     r2,r2
        bf      2b
        mov     r9,r0
        add     r10,r0                  ! glyphs on the line
        mov     #11,r1
        mul.l   r1,r0
        sts     macl,r0
        shlr    r0
        mov     #112,r10
        sub     r0,r10                  ! centred on the screen
3:      mov.l   @r15+,r0
        add     #91,r0                  ! the digits follow Z in the font
        mov.l   a_put,r1
        jsr     @r1
        nop
        dt      r9
        bf      3b
        mov.l   @(8,r15),r0
        tst     r0,r0
        bt      4f
        mov.l   a_x2,r9
        mov.l   a_text,r1
        jsr     @r1
        nop
4:      add     #12,r15
        lds.l   @r15+,pr
        rts
        nop
b_y:        .word B_Y
b_ny:       .word B_NUM_Y
b_ty:       .word B_TECH_Y
        .align 2
b_p1:       .long 0x06070EF4
b_div:      .long 0xCCCCCCCD            ! n * this >> 35 is n / 10
a_str:      .long str_bonus
a_x2:       .long str_x2
a_text:     .long text
a_put:      .long put


! Called for every kill: r4 = enemy.  Keeps r4 and r5.
! A boss's last form sets flag 1 for both players: pay the coins now.
bossk:
        mov     #0x58,r0
        mov.l   @(r0,r4),r2             ! its data record
        mov.l   k_tab,r1
        mov     #7,r3
1:      mov.l   @r1+,r0
        cmp/eq  r0,r2
        bt      2f
        dt      r3
        bf      1b
        rts
        nop
2:      mov.l   k_state,r1
        mov.l   @r1,r0
        or      #1,r0
        mov.l   r0,@r1
        mov.l   @(24,r1),r0
        or      #1,r0
        rts
        mov.l   r0,@(24,r1)
        .align 2
k_state:    .long COINS + 8
k_tab:      .long boss_tab


        .section .tab,"ax"
boss_tab:                               ! data records of the 7 bosses' last forms
        .long 0x000A8500, 0x000ADCCC, 0x000B78B0, 0x000BD16C
        .long 0x000BDEF8, 0x000C5E18, 0x000CC44C
str_build:  .asciz "2026-12-16 BUILD 24"      ! change with each build

        .section .str,"ax"
coin_get:
        mov.l   g_coins,r3
        mov.l   g_p1,r2
        cmp/eq  r2,r14
        bt      1f
        add     #24,r3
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

str_bonus:  .asciz "BONUS"
str_x2:     .asciz "X]"                 ! ']' is the Gothic 2

        .section .pre,"ax"
! Draws the number in r4 at y = r6.  The game's drawer wants the X of the number's
! last digit: r5 for a 1-digit number, moving r3 per extra digit.
num:
        mov     #10,r1
        mov     #10,r2
1:      cmp/hs  r1,r4
        bf      2f
        add     r3,r5
        mul.l   r2,r1
        bra     1b
        sts     macl,r1
2:      mov.l   h_number,r1
        jmp     @r1
        mov     #0,r7

        .align 2
h_number:   .long 0x0600F91E
