"""Tap-to-recall routine: while the dragon is deployed, holding button 3 never
recalls it; only a tap (released within TAP_FRAMES) does.

Runs the four per-frame calls it replaces, hiding button 3 from the game's
dragon handler while deployed and faking a press when a tap is released.
"""
import struct
BASE = 0x120              # unused vector table slots (0x11C-0x1FB are all FF)
TAP_FRAMES = 12
COUNTER = 0x060FFE00        # unused RAM; one byte per player
code=[]; labels={}; fix=[]
def I(*w): code.extend(w)
def L(n): labels[n]=BASE+len(code)*2
def br(op,n): fix.append(('br8',len(code),n)); I(op)
def bt(n): br(0x8900,n)
def bf(n): br(0x8B00,n)
def bra(n): fix.append(('br12',len(code),n)); I(0xA000,0x0009)
def litw(r,n): fix.append(('w',len(code),n)); I(0x9000|r<<8)
def litl(r,n): fix.append(('l',len(code),n)); I(0xD000|r<<8)
def call(n): litl(1,n); I(0x410B,0x64E3)     # jsr, r4 = player

I(0x2FE6,0x2FD6,0x2FC6,0x4F22,0x6E43)        # push; r14 = player
call('F1'); call('F2'); call('F3')           # the calls that came before the handler
I(0xE076,0x0DED,0xE078,0x0CED)               # r13,r12 = held, previous inputs
litl(3,'COUNT'); litl(1,'P1'); I(0x3E10); bt('p1'); I(0x7301)
L('p1'); I(0x6230,0x622C)                    # r2 = frames held
litw(0,'C0'); I(0x01EE); litw(5,'S200'); I(0x2158); bt('clear')   # deployed?
I(0x60D3,0xC802); bt('released')
I(0x60C3,0xC802); bf('washeld')
I(0xE201); bra('hide')                       # new press: start counting
L('washeld'); I(0x2228); bt('hide'); I(0xE100|TAP_FRAMES,0x3217); bt('hide'); I(0x7201)
L('hide'); I(0x2320,0xE1FD)                  # save count; mask = ~button 3
I(0x65D3,0x2519,0xE076,0x0E55)
I(0x65C3,0x2519,0xE078,0x0E55)
bra('handler')
L('released'); I(0x2228); bt('clear'); I(0xE100|TAP_FRAMES,0x3217); bt('clear')
I(0x60D3,0xCB02,0x6503,0xE076,0x0E55)        # tap: fake a new press
I(0x65C3,0xE1FD,0x2519,0xE078,0x0E55)
L('clear'); I(0xE200,0x2320)
L('handler'); call('HANDLER')
I(0xE076,0x0ED5,0xE078,0x0EC5)               # restore the real inputs
I(0x4F26,0x6CF6,0x6DF6,0x000B,0x6EF6)
L('C0'); I(0x00C0)
L('S200'); I(0x0200)
if len(code)&1: I(0x0009)
for n,v in (('F1',0x06011964),('F2',0x06011F52),('F3',0x060120A4),('HANDLER',0x06012228),
            ('COUNT',COUNTER),('P1',0x06070EF4)):
    L(n); I(v>>16, v&0xFFFF)
for kind,i,n in fix:
    pc=BASE+i*2; t=labels[n]
    if kind=='br8': off=(t-(pc+4))//2; assert -128<=off<128,n; code[i]|=off&255
    elif kind=='br12': off=(t-(pc+4))//2; assert -2048<=off<2048,n; code[i]|=off&0xFFF
    elif kind=='w': off=(t-(pc+4))//2; assert 0<=off<256,n; code[i]|=off
    else: off=(t-((pc+4)&~3))//4; assert 0<=off<256,n; code[i]|=off
BLOB=b''.join(struct.pack('>H',w) for w in code)
assert BASE+len(BLOB)<=0x1FC, len(BLOB)
