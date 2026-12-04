#!/usr/bin/env python3
# Minimal 65816 linear disassembler with REP/SEP M/X tracking.
import sys
MN = {}
modes = {}
tbl = """
00 BRK sig;01 ORA dxi;02 COP sig;03 ORA sr;04 TSB dp;05 ORA dp;06 ASL dp;07 ORA dil;08 PHP imp;09 ORA imm;0A ASL acc;0B PHD imp;0C TSB abs;0D ORA abs;0E ASL abs;0F ORA long
10 BPL rel;11 ORA dix;12 ORA di;13 ORA srix;14 TRB dp;15 ORA dpx;16 ASL dpx;17 ORA dily;18 CLC imp;19 ORA absy;1A INC acc;1B TCS imp;1C TRB abs;1D ORA absx;1E ASL absx;1F ORA longx
20 JSR abs;21 AND dxi;22 JSL long;23 AND sr;24 BIT dp;25 AND dp;26 ROL dp;27 AND dil;28 PLP imp;29 AND imm;2A ROL acc;2B PLD imp;2C BIT abs;2D AND abs;2E ROL abs;2F AND long
30 BMI rel;31 AND dix;32 AND di;33 AND srix;34 BIT dpx;35 AND dpx;36 ROL dpx;37 AND dily;38 SEC imp;39 AND absy;3A DEC acc;3B TSC imp;3C BIT absx;3D AND absx;3E ROL absx;3F AND longx
40 RTI imp;41 EOR dxi;42 WDM sig;43 EOR sr;44 MVP bm;45 EOR dp;46 LSR dp;47 EOR dil;48 PHA imp;49 EOR imm;4A LSR acc;4B PHK imp;4C JMP abs;4D EOR abs;4E LSR abs;4F EOR long
50 BVC rel;51 EOR dix;52 EOR di;53 EOR srix;54 MVN bm;55 EOR dpx;56 LSR dpx;57 EOR dily;58 CLI imp;59 EOR absy;5A PHY imp;5B TCD imp;5C JML long;5D EOR absx;5E LSR absx;5F EOR longx
60 RTS imp;61 ADC dxi;62 PER rell;63 ADC sr;64 STZ dp;65 ADC dp;66 ROR dp;67 ADC dil;68 PLA imp;69 ADC imm;6A ROR acc;6B RTL imp;6C JMP ind;6D ADC abs;6E ROR abs;6F ADC long
70 BVS rel;71 ADC dix;72 ADC di;73 ADC srix;74 STZ dpx;75 ADC dpx;76 ROR dpx;77 ADC dily;78 SEI imp;79 ADC absy;7A PLY imp;7B TDC imp;7C JMP axi;7D ADC absx;7E ROR absx;7F ADC longx
80 BRA rel;81 STA dxi;82 BRL rell;83 STA sr;84 STY dp;85 STA dp;86 STX dp;87 STA dil;88 DEY imp;89 BIT imm;8A TXA imp;8B PHB imp;8C STY abs;8D STA abs;8E STX abs;8F STA long
90 BCC rel;91 STA dix;92 STA di;93 STA srix;94 STY dpx;95 STA dpx;96 STX dpy;97 STA dily;98 TYA imp;99 STA absy;9A TXS imp;9B TXY imp;9C STZ abs;9D STA absx;9E STZ absx;9F STA longx
A0 LDY immx;A1 LDA dxi;A2 LDX immx;A3 LDA sr;A4 LDY dp;A5 LDA dp;A6 LDX dp;A7 LDA dil;A8 TAY imp;A9 LDA imm;AA TAX imp;AB PLB imp;AC LDY abs;AD LDA abs;AE LDX abs;AF LDA long
B0 BCS rel;B1 LDA dix;B2 LDA di;B3 LDA srix;B4 LDY dpx;B5 LDA dpx;B6 LDX dpy;B7 LDA dily;B8 CLV imp;B9 LDA absy;BA TSX imp;BB TYX imp;BC LDY absx;BD LDA absx;BE LDX absy;BF LDA longx
C0 CPY immx;C1 CMP dxi;C2 REP imm8;C3 CMP sr;C4 CPY dp;C5 CMP dp;C6 DEC dp;C7 CMP dil;C8 INY imp;C9 CMP imm;CA DEX imp;CB WAI imp;CC CPY abs;CD CMP abs;CE DEC abs;CF CMP long
D0 BNE rel;D1 CMP dix;D2 CMP di;D3 CMP srix;D4 PEI dp;D5 CMP dpx;D6 DEC dpx;D7 CMP dily;D8 CLD imp;D9 CMP absy;DA PHX imp;DB STP imp;DC JML ial;DD CMP absx;DE DEC absx;DF CMP longx
E0 CPX immx;E1 SBC dxi;E2 SEP imm8;E3 SBC sr;E4 CPX dp;E5 SBC dp;E6 INC dp;E7 SBC dil;E8 INX imp;E9 SBC imm;EA NOP imp;EB XBA imp;EC CPX abs;ED SBC abs;EE INC abs;EF SBC long
F0 BEQ rel;F1 SBC dix;F2 SBC di;F3 SBC srix;F4 PEA abs;F5 SBC dpx;F6 INC dpx;F7 SBC dily;F8 SED imp;F9 SBC absy;FA PLX imp;FB XCE imp;FC JSR axi;FD SBC absx;FE INC absx;FF SBC longx
"""
for e in tbl.replace('\n',';').split(';'):
    e=e.strip()
    if not e: continue
    o,m,md=e.split(); MN[int(o,16)]=(m,md)
SZ={'imp':0,'acc':0,'sig':1,'dp':1,'dpx':1,'dpy':1,'dxi':1,'dix':1,'di':1,'dil':1,'dily':1,'sr':1,'srix':1,
    'abs':2,'absx':2,'absy':2,'ind':2,'axi':2,'ial':2,'long':3,'longx':3,'rel':1,'rell':2,'bm':2,'imm8':1}
FMT={'imp':'','acc':'A','sig':'#$%02X','dp':'$%02X','dpx':'$%02X,x','dpy':'$%02X,y','dxi':'($%02X,x)','dix':'($%02X),y',
     'di':'($%02X)','dil':'[$%02X]','dily':'[$%02X],y','sr':'$%02X,s','srix':'($%02X,s),y','abs':'$%04X','absx':'$%04X,x',
     'absy':'$%04X,y','ind':'($%04X)','axi':'($%04X,x)','ial':'[$%04X]','long':'$%06X','longx':'$%06X,x','imm8':'#$%02X'}
def dis(data, base, start, end, m16=True, x16=True, labels=None):
    pc=start; out=[]
    while pc<end:
        i=pc-base; op=data[i]; mn,md=MN[op]
        if md=='imm': n=2 if m16 else 1
        elif md=='immx': n=2 if x16 else 1
        else: n=SZ[md]
        b=data[i+1:i+1+n]; v=int.from_bytes(b,'little')
        if md in('imm','immx'): s='#$%0*X'%(n*2,v)
        elif md=='rel': s='$%04X'%((pc+2+(v-256 if v>127 else v))&0xffff)
        elif md=='rell': s='$%04X'%((pc+3+(v-65536 if v>32767 else v))&0xffff)
        elif md=='bm': s='$%02X,$%02X'%(b[1],b[0])
        else: s=(FMT[md]%v if '%' in FMT[md] else FMT[md])
        if mn=='REP':
            if v&0x20: m16=True
            if v&0x10: x16=True
        if mn=='SEP':
            if v&0x20: m16=False
            if v&0x10: x16=False
        tag = ('a16' if m16 else 'a8')+('i16' if x16 else 'i8')
        lab = labels.get(pc,'') if labels else ''
        out.append('%-10s %04X: %-12s %s %-16s ;%s'%(lab,pc,' '.join('%02x'%c for c in data[i:i+1+n]),mn,s,tag))
        pc+=1+n
    return out
if __name__=='__main__':
    f=sys.argv[1]; base=int(sys.argv[2],16); s=int(sys.argv[3],16); e=int(sys.argv[4],16)
    m=sys.argv[5] if len(sys.argv)>5 else '1616'
    d=open(f,'rb').read()
    print('\n'.join(dis(d,base,s,e,m[:2]=='16',m[2:]=='16')))
