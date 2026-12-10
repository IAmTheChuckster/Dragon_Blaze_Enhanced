! Coin magnet and kill-chain score multiplier for Dragon Blaze.
! Assembled with sh-elf-as --isa=sh2 -big, linked to run from ROM at 0x32520.

        .equ RANGE,     80              ! pull radius in pixels around the rider
        .equ PULL,      9               ! pixels per frame
        .equ MAXMULT,   64
        .equ WINDOW,    60              ! frames to get the next kill (1 s)
        .equ XOFF,      -92             ! multiplier position from the score's
        .equ SCORE_Y,   0x12e           ! HUD y of the score (counts up from the bottom)
        .equ DROP,      36              ! pixels below the score
        .equ P2_RIGHT,  218             ! right edge of the 2P multiplier
        .equ ADVANCE,   12              ! glyph spacing
        .equ TEXT_X,    52              ! "BONUS READY" left edge
        .equ TEXT_Y,    SCORE_Y - 22    ! just under the score line
        .equ TEXT_ADV,  11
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
        ! --- "BONUS READY" while a boss core is open (Technical Bonus)
        mov.l   objects,r9              ! r9 = enemy object
        mov     #64,r10
        shll    r10                     ! r10 = 128 objects
scan:   mov     #0x58,r0
        mov.l   @(r0,r9),r1             ! its data record
        mova    cores,r0
        mov     r0,r2
        mov     #6,r3
6:      mov.l   @r2+,r0
        cmp/eq  r0,r1
        bt      is_core
        dt      r3
        bf      6b
not_open:
        mov.w   obj_size,r0
        add     r0,r9
        dt      r10
        bf      scan
        mov.l   a_countdown,r1
        jmp     @r1
        nop
is_core:
        mov     #0x28,r0
        mov.w   @(r0,r9),r0             ! 1 while it can be hit
        cmp/eq  #1,r0
        bf      not_open
        mov     #0x3c,r0
        mov.l   @(r0,r9),r0             ! zero until it has opened
        tst     r0,r0
        bt      not_open

        mov.l   cd_state,r1
        mov     #0,r0
        mov.w   r0,@(4,r1)              ! it's open: nothing left to count
        mova    text,r0
        mov     r0,r9
text_go:                                ! r9 = string to show
        mov     #TEXT_X,r8
letter: mov.b   @r9+,r0
        tst     r0,r0
        bt      finish
        cmp/eq  #32,r0                  ! space
        bt      7f
        mov.w   tile_base,r1
        add     r1,r0
        extu.w  r0,r0
        add     #-12,r15                ! build a sprite record on the stack
        mov.l   r0,@(8,r15)
        mov.l   rec0,r1
        mov.l   r1,@r15
        mov.l   rec1,r1
        mov.l   r1,@(4,r15)
        mov     r15,r4
        mov     r8,r5
        mov.w   text_y,r6
        mov     #0,r7
        mov     #2,r0
        mov.l   r0,@-r15                ! priority
        mov.l   draw_sprite,r1
        jsr     @r1
        nop
        add     #16,r15
7:      bra     letter
        add     #TEXT_ADV,r8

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
text_y:   .word TEXT_Y
obj_size: .word 0x400
tile_base: .word 0x9170 - 'A'           ! the font's A is tile 0x9170
range2:   .word RANGE * RANGE
kill_r2:  .word KILL_R * KILL_R
mult_y:   .word SCORE_Y - DROP

        .align 2
times_glyph:                            ! the font's multiply sign, tile 0x90ad
        .word 0x0000, 0x0400, 0x1000, 0x0000, 0x0000, 0x90ad
a_countdown: .long countdown
cd_state:    .long CD_STATE
rec0:        .long 0x00000400
rec1:        .long 0x10000000
objects:     .long 0x0608037C
cores:       .long 0x000A851C, 0x000ADCE8, 0x000B6AAC   ! the six boss cores
             .long 0x000BBD38, 0x000BDF14, 0x000C571C
text:        .asciz "BONUS READY"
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
2:      mov     r6,r5                   ! start again from the current score
3:      cmp/hs  r5,r3
        bf      5f
        bra     3b
        add     r6,r5
5:      mov.l   r5,@r2
4:      rts
        nop

        .align 2
e_state:    .long 0x060FFE28
e_p1:       .long 0x06070EF4
e_step:     .long 500000

! ---------------------------------------------------------------------------
! Countdown to the Technical Bonus.  Each boss's core opens a fixed time after
! its final phase begins, so when that phase's object appears we count down.
! (Boss 6's core waits for damage instead of a timer: no countdown there.)
        .equ CD_STATE,  0x060FFE30      ! u32 object, u16 frames left, u16 clock, text
        .equ DIGIT0,    'Z' + 1         ! the digits follow Z in the font

        .section .low,"ax"
countdown:
        mov.l   c_state,r11
        mov.l   c_objects,r9
        mov     #64,r10
        shll    r10
1:      mov     #0x58,r0
        mov.l   @(r0,r9),r1             ! the object's data record
        mov.l   c_anchors,r2
        mov     #5,r3
2:      mov.l   @r2+,r0
        cmp/eq  r0,r1
        bt      4f
        dt      r3
        bf      2b
3:      mov.w   c_size,r0
        add     r0,r9
        dt      r10
        bf      1b
        mov     #0,r0                   ! no final phase running
        bra     9f
        mov.l   r0,@r11
4:      mov     #0x28,r0
        mov.w   @(r0,r9),r0
        cmp/eq  #1,r0                   ! still alive?
        bf      3b
        mov.l   @r11,r0
        cmp/eq  r9,r0
        bt      5f
        mov.l   r9,@r11                 ! just started: load its time
        mov.l   c_anchors,r1
        add     #20,r1                  ! the times follow the five anchors
        mov     #5,r0
        sub     r3,r0
        shll    r0
        mov.w   @(r0,r1),r0
        mov.w   r0,@(4,r11)
5:      mov.l   c_clock,r1
        mov.l   @r1,r1
        exts.w  r1,r1
        mov.w   @(6,r11),r0
        cmp/eq  r0,r1
        bt      6f                      ! the other player's HUD, same frame
        mov     r1,r0
        mov.w   r0,@(6,r11)
        mov.w   @(4,r11),r0
        cmp/pl  r0
        bf      6f
        add     #-1,r0
        mov.w   r0,@(4,r11)
6:      mov.w   @(4,r11),r0
        cmp/pl  r0
        bf      9f
        mov     #0,r1                   ! r1 = seconds, rounded up
        mov     #60,r2
7:      sub     r2,r0
        cmp/pl  r0
        bt/s    7b
        add     #1,r1
        mov.l   c_format,r2
        jmp     @r2
        nop
9:      mov.l   c_finish,r1
        jmp     @r1
        nop
c_size:    .word 0x400
        .align 2
c_objects: .long 0x0608037C
c_anchors: .long anchors
c_state:   .long CD_STATE
c_clock:   .long 0x0607C538
c_format:  .long format
c_finish:  .long finish

        .text
! r1 = seconds, r11 = state: build "BONUS nn" in RAM and show it
format:
        mov     r11,r9
        add     #8,r9
        mov     r9,r2
        mov.l   a_label,r0
        mov     #6,r3
1:      mov.b   @r0+,r10                ! "BONUS "
        mov.b   r10,@r2
        add     #1,r2
        dt      r3
        bf      1b
        mov     #-1,r3                  ! r3 = tens
        mov     #10,r0
2:      add     #1,r3
        cmp/ge  r0,r1
        bt/s    2b
        add     #-10,r1
        add     #10,r1
        tst     r3,r3
        bt      3f
        add     #DIGIT0,r3
        mov.b   r3,@r2
        add     #1,r2
3:      add     #DIGIT0,r1
        mov.b   r1,@r2
        mov     #0,r0
        mov.b   r0,@(1,r2)
        mov.l   a_text_go,r1
        jmp     @r1
        nop
        .align 2
a_text_go:  .long text_go
a_label:    .long text            ! reuse the start of "BONUS READY"

        .section .tab,"a"               ! a gap in the vector table at 0xE8
anchors:    .long 0x000A8500, 0x000ADCCC, 0x000B78B0, 0x000BD16C, 0x000BDEF8
times:      .word 676, 613, 866, 763, 2047     ! frames until the core opens

