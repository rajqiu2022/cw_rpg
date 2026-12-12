from mesh import *
wood='693b29';beam='4d2c21';deep='361e1a';rim='aa6940';gilt='d39a52';teal='3e5456'
def lantern(x,y,z):
 stick((x,y+.32,z),(x,y+.76,z),.009,beam)
 for j in (-1,1):
  stick((x,y+j*.272,z),(x,y+j*.314,z),.136,deep,2,n=22)
  hoop((x,y+j*.283,z),.136,.011,gilt,1)
 rings([(-.282,.109),(-.211,.177),(-.12,.211),(.12,.211),(.211,.177),(.282,.109)],'ff7b2b',7,n=32,origin=(x,y,z))
 for i in range(-5,6):
  hoop((x,y+i*.046,z),.205-max(abs(i)-2,0)**1.6*.0068,.004,'cc4c1f',0,n=24)
 for j in range(8):
  a=j*pi/4;line=[(x+sin(a)*r,y+h,z+r*cos(a)) for h,r in [(-.28,.115),(-.15,.202),(0,.205),(.15,.202),(.28,.115)]]
  path(line,.005,'932414',0,6)
 stick((x,y-.32,z),(x,y-.5,z),.014,gilt,1)
 ball((x,y-.433,z),.047,'a82514',1,12)
 for j in range(-3,4):
  stick((x+j*.003,y-.475,z),(x+.016*j,y-.666+.02*cos(j),z),.007,'b42615',0,.011,n=6)

def roof(x,y,z,w,sgn,tiles=1):
 # kicked eaves, alternating half round barrel tiles 
 def upturn(u):return .415*abs(u)**7
 num=int(w/.168)
 for j in range(num):
  u=(j+.5)/num*2-1;xx=x+u*w*.5;h=y+upturn(u)
  angle=-sgn*.515
  box((xx,h+.345,z-.575*sgn),(w/num+.01,.109,1.62),teal,3,rx(-angle))
  stick((xx,h-.023,z+sgn*.157),(xx,h+.788,z-sgn*1.212),.048,'597176' if j%3 else '48575e',3,n=9)
  if tiles:
   for l in range(1,6):
    stick((xx,h-.01+.123*l,z+sgn*(.15-.208*l)),(xx,h+.005+.123*l,z+sgn*(.122-.208*l)),.053,'607576',3,n=8)
  stick((xx,h-.013,z+sgn*.179),(xx,h-.009,z+sgn*.153),.056,'778584',3,n=12)
  if j%2:box((xx,h-.12,z-sgn*.34),(.125,.13,.82),wood,2,rx(.22*sgn))
 for ht,rad,c in [(-.14,.065,beam),(-.2,.032,rim),(-.242,.026,deep)]:
  path([(x+w*u/2,y+upturn(u)+ht,z-.084*sgn) for u in np.linspace(-1,1,17)],rad,c,2,n=8,steps=2)
def window(x,y,z,side,lit):
 def B(dx,dy,dz,w,h,d,c,mat=2):box((x+dx,y+dy,z+side*dz),(w,h,d),c,mat)
 B(0,0,.021,1.62,1.59,.18,beam)
 B(0,.054,.12,1.406,1.233,.03,'ffbd63' if lit else 'a99070',7 if lit else 0)
 for i in range(-5,6):
  B(i*.129,.07,.158,.03 if i%3 else .056,1.28,.059,wood)
 for i in [-.536,-.41,-.28,.457,.55,.66]:B(0,i,.161,1.437,.036,.062,wood)
 for j in [-1,1]:B(j*.735,.01,.173,.09,1.47,.096,wood);B(j*.678,0,.18,.013,1.381,.017,gilt)
 B(0,-.69,.141,1.81,.15,.32,wood)
 B(0,.851,.143,1.857,.12,.32,wood)
def inn(z,side=1,main=True):
 box((0,2.91,z-.205*side),(13.6,5.83,.35),'d3b48a',3) if not main else None
 for i in [-1,1]:
  if main:box((i*3.99,2.86,z-.222*side),(5.95,5.71,.386),'dfcaac',3)
  box((i*3.99,.17,z+.025*side),(6,.34,.27),'786554',3)
  box((i*3.95,.405,z+.029*side),(5.97,.12,.17),wood,2)
  for l in range(3):
   xx=(2.283+l*2.32)*i
   window(xx,1.553,z,side,main or l==1)
   window(xx,4.212,z,side,l==0)
 for x in (-5.66,-3.385,-1.09,1.09,3.385,5.66):
  box((x,2.713,z+side*.071),(.19,5.424,.181),wood,2)
  box((x,.228,z+side*.077),(.29,.456,.27),'857569',3)
  for y in (.49,2.316,2.6,3.27,5.11):box((x,y,z+side*.08),(.26,.058,.244),rim,2)
  for h in (0,2.586):
   for i in range(3):
    box((x,2.42+i*.108+h,z+side*(.226+i*.081)),(.332+.152*i,.117,.448+.11*i),[rim,wood,deep][i],2)
   stick((x,2.04+h,z),(x,2.606+h,z+side*.71),.067,beam,2,n=8)
 if main:
  box((0,4.109,z-.17),(2.2,3.304,.28),'c99971',3)
  window(0,4.206,z,side,True)
 for y in [2.47,2.681,3.221,5.23,5.375]:
  box((0,y,z+side*.11),(13.94,.161,.2),beam,2)
  box((0,y+.056,z+side*.221),(13.936,.029,.018),rim,2)
 roof(0,2.958,z+.97*side,13.92,side,main)
 roof(0,5.623,z+1.26*side,14.21,side,False)
 if main:
  for x in (-1.41,1.41):lantern(x,2.13,.732)
  box((0,.025,.182),(2.46,.175,1.35),'806b58',3)
  box((0,.01,.956),(2.67,.092,.257),'9a8773',3)
  box((0,2.01,-2.85),(6,5.4,.24),deep,2)
  box((0,0,-1.53),(6,.21,2.84),'603727',2)
  box((0,2.36,-1.24),(3.1,.142,2.72),deep,2)
  for i in [-1,1]:
   box((1.28*i,1.42,-1.44),(.28,2.84,2.85),beam,2)
   box((.986*i,1.297,.13),(.13,2.37,.244),beam,2)
  for j in (0,1):
   node('door'+str(j));s=1-2*j
   for i in range(6):
    box((s*(i+.5)*.152,1.224,0),(.149,2.206,.119),['77442c','7d492f','72412c'][i%3],2)
   for y in (.27,.673,1.865,2.195):
    box((s*.454,y,.066),(.91,.101,.064),beam,2)
    for x in (.068,.216,.694,.841):ball((s*x,y,.112),(.022,.022,.012),gilt,1,12)
   for x in (.051,.855):box((s*x,1.216,.068),(.086,2.184,.069),wood,2)
   ball((s*.688,1.272,.109),(.111,.127,.036),'4b3021',1)
   ball((s*.688,1.265,.145),.039,gilt,1)
   hoop((s*.688,1.185,.151),.082,.014,gilt,1,rx(pi/2),28)
  node('world')
def crate(x,y,z,d):
 box((x,y+.347*d,z),(.94*d,.688*d,.71*d),'935737',2)
 for j in range(6):
  box((x+(j-2.5)*.151*d,y+.344*d,z+.359*d),(.144*d,.615*d,.032*d),'bc7f49' if j%2 else 'b27342',2)
 for i in (-1,1):
  for dy in [.057,.637]:
   box((x,y+dy*d,z+i*.382*d),(1.03*d,.103*d,.082*d),wood,2)
   box((x+.478*d*i,y+dy*d,z),(.112*d,.112*d,.82*d),wood,2)
  box((x+i*.409*d,y+.357*d,z+.389*d),(.131*d,.537*d,.058*d),rim,2)
  for yy in [.072,.548]:ball((x+i*.409*d,y+yy*d,z+.433*d),.021*d,'413934',1,12)
  box((x+.284*i*d,y+.703*d,z),(.071*d,.048*d,.8*d),'685340',2)
def jar(x,z,r):
 rings([(h*r,w*r) for h,w in [(0,.58),(.22,.71),(1.1,.965),(1.52,.96),(1.71,.74),(1.77,.412),(1.9,.415),(1.935,.52),(1.985,.54)]],'623327',6,24,(x,0,z))
 stick((x,r*1.98,z),(x,r*2.03,z),r*.541,'b53f1e',8)
 hoop((x,1.872*r,z),.476*r,.024,'d49750')
def clump(o,r,rng,shade):
 for j in range(29):
  a=rng.uniform(0,6.28);b=rng.uniform(-1,1);h=sqrt(1-b*b)
  x,y,z=o+v(sin(a)*h,b*.72,cos(a)*h)*r*rng.uniform(.59,1.)
  colr=tuple(col(shade)*rng.uniform(.66,1.24))
  ball((x,y,z),(r*.318,r*.174,r*.331),colr,9,8,rz(a))
def tree(x,z,h,seed):
 rng=np.random.default_rng(seed)
 line=[(x,0,z),(x-.18,h*.321,z+.14),(x+.13,.51*h,z),(x+.24,.79*h,z+.19),(x-.1,h,z+.02)]
 path(line,[.26,.199,.16,.11,.039],beam,2,steps=4)
 for i in range(13):
  a=i*2.4;cosine=cos(a);sine=sin(a);length=rng.uniform(.84,2.53)
  top=(x+cosine*length,h*rng.uniform(.68,1.138),z+sine*length)
  path([line[2 if i%2 else 3],(x+.16+.533*length*cosine,top[1]*.832,z+.58*length*sine),top],[.103,.061,.016],wood,2,steps=2)
  clump(v(*top),rng.uniform(.54,1.17),rng,['d9832a','b75521','ecae3a','aa481f','d87424'][i%5])
def leaf(x,y,z,angle,size,c):
 m=trans(x,y,z)@ry(angle)
 arr=[]
 for u in np.linspace(0,1,10):
  w=sin(pi*u)**.83*.147
  arr.append([(size*(l*w+.12*sin(u*pi)),size*(.121*sin(pi*u)-.04*abs(l)*sin(pi*u)),size*u) for l in (-1,0,1)])
 emit(surf(np.array(arr,F),loop=False),c,m,8)
def town():
 node('world')
 rng=np.random.default_rng(593)
 box((0,-.115,4),(40,.20,40),'b7956b',3)
 for j in range(-1,19):
  for i in range(-11,12):
   x=i*.78+(j%2)*.389
   cc=tuple(col('a38970')*rng.uniform(.85,1.08))
   box((x,-.048+rng.uniform(-.007,.006),j*.447),(.768,.095,.435),cc,3)
 inn(0);inn(9.15,-1,False)
 for j,x in enumerate((-4.65,4.88,-4.48,4.85,-5.6,6.2)):
  tree(x,[4.19,5.36,7.66,8.29,6.08,3.06][j],4.64+.38*cos(j),43+j)
 for j in range(3):
  for x in (-1,1):clump(v(x*(3.51+j*.66),.28,3.62+.11*j),.584,rng,'75844c')
 for i in range(193):
  x,z=rng.uniform(-4.7,4.7),rng.uniform(.31,8.7)
  if abs(x)<2 and z<3.7:continue
  leaf(x,.008,z,rng.uniform(0,6.28),rng.uniform(.063,.174),rng.choice(['d57923','c15117','e5a036']))
 crate(-2.405,.013,.763,1.035);crate(-3.427,.01,.628,.894);crate(-3.131,.676,.668,.652)
 for x,z,r in [(2.14,.62,.326),(2.72,.62,.254),(2.51,1.093,.18),(-4.3,1.14,.355)]:jar(x,z,r)
 leaf(-2.272,.012,1.103,1.02,.477,'70c436')
 path([(-2.272,.016,1.103),(-2.034,.076,1.174),(-1.872,.021,1.351)],[.007,.004,.0003],'acd554')
 for j in range(32):
  node('flutter'+str(j))
  ball((0,0,0),(.024,.004,.05),['e99022','d9510e','eead30'][j%3],0,8)
 for j in range(84):
  node('dust'+str(j))
  ball((0,0,0),.003+.003*sin(j)**2,'ffe699',7,6)
def breeze(t):
 a=ease(t,1.79,3.095)
 setpose('door0',trans(-.917,0,.004)@ry(-1.513*a-.024*bell(t,3.01,3.62,.24)))
 setpose('door1',trans(.917,0,0))
 for j in range(32):
  x=sin(j*27)*3.5+.56*sin(t*.96+j);y=5.18-(t*(.51+.16*sin(j))+j*1.634)%5.5;z=2.81+2.07*sin(j*11.24)
  setpose('flutter'+str(j),trans(x,y,z)@rx(2*t+j*8)@rz(j+t*1.56))
 for j in range(84):
  x=3.7*cos(9.28*j)+.24*sin(t+j);y=(j*.85+t*.093)%4.8;z=3.2+2.8*sin(14.69*j)
  setpose('dust'+str(j),trans(x,y,z)@sc(.12+.8*(.5+.5*sin(2*t+j))))

