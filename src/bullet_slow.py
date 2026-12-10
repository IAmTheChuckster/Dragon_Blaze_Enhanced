"""Enemy bullets move at half speed while they overlap a launched dragon.

Replaces the position update in the enemy bullet routine (0x060191C0). Only
that frame's step is halved; the bullet's velocity is untouched, so it is back
to normal speed as soon as it leaves the dragon.
"""
import struct
BASE = 0x30               # unused vector table slots (0x2C-0x107 are all FF)
HALF_W = HALF_H = 22          # pixels either side of the dragon's centre
PLAYERS = (0x06070EF4, 0x060711FC)
LAUNCHED = 0x1F00             # state bits while the dragon is off the rider
code=[]; labels={}; fix=[]
def I(*w): code.extend(w)
def L(n): labels[n]=BASE+len(code)*2
def br(op,n): fix.append(('br8',len(code),n)); I(op)
def bt(n): br(0x8900,n)
def bf(n): br(0x8B00,n)
def litw(r,n): fix.append(('w',len(code),n)); I(0x9000|r<<8)
def litl(r,n): fix.append(('l',len(code),n)); I(0xD000|r<<8)

I(0x2F46,0x2F56,0x2F66)             # push r4,r5,r6
I(0xE600)                           # r6 = 0: not inside a dragon
for p,_ in enumerate(PLAYERS):
    litl(4,'P%d'%p)                 # r4 = player
    litw(0,'C0'); I(0x014E); litw(2,'MASK'); I(0x2128); bt('next%d'%p)
    litw(0,'DRAGON'); I(0x6543,0x350C)        # r5 = &dragon X,Y
    I(0x51E1,0x6252,0x3128,0x4111); bt('absx%d'%p); I(0x611B)
    L('absx%d'%p); litl(2,'W'); I(0x3127); bt('next%d'%p)
    I(0x51E2,0x5251,0x3128,0x4111); bt('absy%d'%p); I(0x611B)
    L('absy%d'%p); litl(2,'H'); I(0x3127); bt('next%d'%p)
    I(0xE601)
    L('next%d'%p)
I(0x53EA,0x2668); bt('x'); I(0x4321)          # r3 = vx, halved if inside
L('x'); I(0x52E1,0x323C,0x1E21)               # X += r3
I(0x53EB,0x2668); bt('y'); I(0x4321)          # r3 = vy, halved if inside
L('y'); I(0x51E2,0x313C,0x1E12)               # Y += r3
I(0x53EB)                                     # leave registers as the game did
I(0x66F6,0x65F6,0x64F6)                       # pop r6,r5,r4
I(0x000B,0xE046)                              # return with r0 = 70
for n,v in (('C0',0xC0),('MASK',LAUNCHED),('DRAGON',0x2F4)):
    L(n); I(v)
if len(code)&1: I(0x0009)
for n,v in [('P%d'%i,p) for i,p in enumerate(PLAYERS)]+[('W',HALF_W<<16),('H',HALF_H<<16)]:
    L(n); I(v>>16, v&0xFFFF)
for kind,i,n in fix:
    pc=BASE+i*2; t=labels[n]
    if kind=='br8': off=(t-(pc+4))//2; assert -128<=off<128,n; code[i]|=off&255
    elif kind=='w': off=(t-(pc+4))//2; assert 0<=off<256,n; code[i]|=off
    else: off=(t-((pc+4)&~3))//4; assert 0<=off<256,n; code[i]|=off
BLOB=b''.join(struct.pack('>H',w) for w in code)
assert BASE+len(BLOB)<=0x104, len(BLOB)

# the 18 bytes at 0x06019278: call the routine, then continue at 0x0601928A
SITE = 0x06019278
ORIGINAL = bytes.fromhex('53eae04652e1323c1e2153eb51e2313c1e12')
HOOK = bytes.fromhex('d102' '410b' '0009' 'a004' '0009' '0009') + struct.pack('>I',BASE) + bytes.fromhex('0009')
assert len(HOOK)==len(ORIGINAL)
