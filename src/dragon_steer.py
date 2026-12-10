"""Dragon steering routine. Wraps the per-frame player movement call."""
import struct
BASE = 0x248
code=[]; labels={}; fix=[]
def I(*w): code.extend(w)
def L(n): labels[n]=BASE+len(code)*2
def bt(n): fix.append(('br',len(code),n)); I(0x8900)
def bf(n): fix.append(('br',len(code),n)); I(0x8B00)
def litw(r,n): fix.append(('w',len(code),n)); I(0x9000|r<<8)
def litl(r,n): fix.append(('l',len(code),n)); I(0xD000|r<<8)

I(0x2FE6,0x2FD6,0x2FC6,0x4F22)      # push r14,r13,r12,pr
I(0x6E43)                           # r14 = player
I(0xE076,0x00ED,0xC802); bt('plain')            # button 3 held?
litw(0,'C0'); I(0x01EE); litw(2,'S1200'); I(0x2128); bt('plain')   # dragon out (hovering or held)?
litl(1,'GAME'); I(0x6111,0x611D,0xE20A,0x3127); bt('plain')        # same early-outs as the game
I(0xE07E,0x00ED,0xC810); bf('plain')
I(0x5DE1,0x5CE2)                    # r13,r12 = rider X,Y before moving
litl(1,'MOVE'); I(0x410B,0x64E3)    # run the normal movement
I(0x51E1,0x31D8,0x4121,0x31DC,0x1E11)   # rider X = old + (new-old)/2
I(0x51E2,0x31C8,0x4121,0x31CC,0x1E12)   # rider Y likewise
I(0xE076,0x07ED)                    # r7 = held inputs
I(0x55EA,0x56EB)                    # r5,r6 = straight X,Y speed
I(0x6073,0xC8C0); bt('straight'); I(0xC830); bt('straight')
I(0x55ED,0x56EC)                    # diagonal speeds
L('straight')
# The deployed dragon's true position is in the animation node: *(anchor+32), +28/+32 (16.16)
litw(0,'ANCHOR'); I(0x03EE,0x2338); bt('done')
I(0x5438,0x2448); bt('done')        # r4 = node
I(0x5147,0x5248)                    # r1,r2 = dragon X,Y
I(0x6073)
I(0xC820); bt('nr'); I(0x315C)
L('nr'); I(0xC810); bt('nl'); I(0x3158)
L('nl'); I(0xC880); bt('nu'); I(0x326C)
L('nu'); I(0xC840); bt('nd'); I(0x3268)
L('nd'); litw(0,'TABLE'); I(0x03EE) # r3 = character table with screen limits
litw(0,'XMIN'); I(0x053D,0x4528,0x3517); bf('a'); I(0x6153)
L('a'); litw(0,'XMAX'); I(0x053D,0x4528,0x3157); bf('b'); I(0x6153)
L('b'); litw(0,'YMIN'); I(0x053D,0x4528,0x3527); bf('c'); I(0x6253)
L('c'); litw(0,'YMAX'); I(0x053D,0x4528,0x3257); bf('d'); I(0x6253)
L('d'); I(0x1417,0x1428)            # store in the node
litw(0,'ANCHOR'); I(0x03EE)         # and update this frame's copies
I(0x6513,0x4529,0xE030,0x0355)
I(0x6523,0x4529,0xE032,0x0355)
litw(0,'DRAGON'); I(0x65E3,0x350C,0x2512,0x1521)
L('done')
I(0x4F26,0x6CF6,0x6DF6,0x000B,0x6EF6)
L('plain'); I(0x64E3,0x4F26,0x6CF6,0x6DF6); litl(1,'MOVE'); I(0x412B,0x6EF6)
for n,v in (('C0',0xC0),('S1200',0x1200),('DRAGON',0x2F4),('TABLE',0x300),('XMIN',0x88),('XMAX',0x8A),('YMIN',0x8C),('YMAX',0x8E),('ANCHOR',0x2FC)):
    L(n); I(v)
if len(code)&1: I(0x0009)
for n,v in (('GAME',0x06060000),('MOVE',0x0601005E)):
    L(n); I(v>>16, v&0xFFFF)
for kind,i,n in fix:
    pc=BASE+i*2; t=labels[n]
    if kind=='br': off=(t-(pc+4))//2; assert -128<=off<128,n; code[i]|=off&255
    elif kind=='w': off=(t-(pc+4))//2; assert 0<=off<256,n; code[i]|=off
    else: off=(t-((pc+4)&~3))//4; assert 0<=off<256,n; code[i]|=off
BLOB=b''.join(struct.pack('>H',w) for w in code)
assert BASE+len(BLOB)<=0x3F8
