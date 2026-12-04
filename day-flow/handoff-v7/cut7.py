import json,subprocess,sys
import os
names=['main','snz','snzlast','snzskip','off','perm','cam','timeout','timeoutcam','chars']
R={k:json.load(open(f'raw/{k}.json')) for k in names if os.path.exists(f'raw/{k}.json')}
def M(s,k): return R[s]['marks'][k]
C={
'T1':('main',M('main','A')-0.4,M('main','S')-0.1),
'T16':('main',M('main','S')-0.5,M('main','G')-0.1),
'E21':('main',M('main','S')+1.2,M('main','G')+0.2),
'T3':('main',M('main','G')-0.4,M('main','G')+3.0),
'E12':('main',M('main','G')+0.5,M('main','Q')-0.2),
'T5':('main',M('main','G')+0.5,M('main','Q')+0.3),
'E22':('main',M('main','Q')-0.4,M('main','Sh')-0.2),
'E13':('main',M('main','Sh')-0.4,M('main','Sh')+1.6),
'T6':('main',M('main','Sh')-0.4,M('main','Sh2')+1.4),
'T7':('main',M('main','C')-0.4,M('main','O')-0.2),
'E7':('main',M('main','C')-0.4,M('main','O')+1.6),
'E8':('main',M('main','C')+0.2,M('main','O')-0.2),
'T8':('main',M('main','O')-0.4,M('main','M')-0.2),
'E3':('main',M('main','O')-0.4,M('main','O')+3.2),
'E5':('main',M('main','O')+1.5,M('main','M')-0.2),
'T9':('main',M('main','M')-0.4,M('main','end')),
'E11':('main',M('main','M')-0.4,M('main','end')),
'T17':('snz',M('snz','Z')-0.4,M('snz','S2')-0.1),
'E16':('snz',M('snz','Z')-0.4,M('snz','E')-0.1),
'T17_last':('snzlast',M('snzlast','Z')-0.4,M('snzlast','end')),
'T17_skip':('snzskip',M('snzskip','Z')-0.4,M('snzskip','end')),
'T18':('snz',M('snz','Go')-0.4,M('snz','X')-0.2),
'T19':('snz',M('snz','X')-0.4,M('snz','B')-0.2),
'E6':('snz',M('snz','X')+0.3,M('snz','B')+1.4),
'T20':('snz',M('snz','B')-0.4,M('snz','end')),
'T10':('off',M('off','G1')-0.4,M('off','end')),
'E14':('off',M('off','G1')-0.4,M('off','end')),
'E20':('off',M('off','G1')-0.4,M('off','G1')+1.6),
'E1':('off',M('off','G1')-0.4,M('off','G1')+3.2),
'T11':('perm',M('perm','P')-0.4,M('perm','end')),
'E18':('perm',M('perm','P')+1.0,M('perm','I')-0.2),
'E19':('perm',M('perm','H')-0.4,M('perm','Y')+0.6),
'T12':('cam',M('cam','G')-0.4,M('cam','end')),
'E10':('cam',M('cam','G')-0.4,M('cam','B')-0.2),
'T13':('timeout',M('timeout','T')-0.4,M('timeout','F')-0.2),
'T13_cam':('timeoutcam',M('timeoutcam','T')-0.4,M('timeoutcam','end')),
'E9':('timeout',M('timeout','T')+0.3,M('timeout','F')-0.2),
'T14':('timeout',M('timeout','F')-0.4,M('timeout','end')),
'E15':('timeout',M('timeout','F')-0.4,M('timeout','F')+3.6),
**({} if 'chars' not in R else {'E4':('timeout',M('timeout','F')+2.6,M('timeout','end')),
'E2':('chars',M('chars','C1t')-0.3,M('chars','C1d'))}),
}
for i in (range(1,6) if 'chars' in R else []):
    k=f'C{i}'; C[k]=('chars',M('chars',k)-0.2,M('chars',k+'e'))
ZOOM={'E21':(0,620,402,240),'E22':(170,28,232,110),'E14':(0,55,220,120),'E20':(0,55,220,120),'E11':(0,55,220,120),'E16':(0,40,402,260)}
OFF=0.6
only=sys.argv[1:] 
for k,(s,a,b) in C.items():
    if only and k not in only: continue
    a=max(0,a-OFF); b=b-OFF
    if k in ZOOM:
        x,y,w,h=ZOOM[k]; vf=f'crop={w}:{h}:{90+x}:{32+y},scale={w*2}:{h*2}:flags=lanczos'
    else: vf='crop=402:874:90:32'
    subprocess.run(['ffmpeg','-v','error','-y','-ss',f'{a:.2f}','-i',R[s]['video'],'-t',f'{b-a:.2f}','-vf',vf,'-c:v','libx264','-crf','26','-preset','medium','-pix_fmt','yuv420p','-movflags','+faststart','-an',f'clips/kk_motion_{k}.mp4'],check=True)
print('ok',len(C))
