/* Original toy dioramas. All coordinates, lighting and geometry are local to
   each SVG so the same drawing can appear multiple times on a single board. */
(() => {
  'use strict';
  const svg = (w,h,scene) => '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 '+w+' '+h+'" preserveAspectRatio="xMidYMid meet" aria-hidden="true" focusable="false" stroke-linecap="round" stroke-linejoin="round">'+scene+'</svg>';
  const grp = (tx,s) => '<g transform="'+tx+'">'+s+'</g>';
  const at = (x,y,k,s) => grp('translate('+x+' '+y+') scale('+k+')',s);
  const repeat = (n,f) => Array.from({length:n},(_,i)=>f(i)).join('');
  const path = (d,c,alpha=1) => '<path d="'+d+'" fill="#'+c+'" opacity="'+alpha+'"/>';
  const line = (d,c,w=1,alpha=1) => '<path d="'+d+'" fill="none" stroke="#'+c+'" stroke-width="'+w+'" opacity="'+alpha+'"/>';
  const oval = (x,y,rx,ry,c,alpha=1) => '<ellipse cx="'+x+'" cy="'+y+'" rx="'+rx+'" ry="'+ry+'" fill="#'+c+'" opacity="'+alpha+'"/>';
  const rect = (x,y,w,h,r,c) => '<rect x="'+x+'" y="'+y+'" width="'+w+'" height="'+h+'" rx="'+r+'" fill="#'+c+'"/>';
  const poly = (pts,c) => path('M'+pts.join('L')+'Z',c);
  const shade = (x,y,w,h) => oval(x,y,w,h,'10345d',.065)+oval(x,y,w*.88,h*.78,'13415a',.10)+oval(x,y-1,w*.65,h*.50,'233b54',.15);
  // Palettes are ordered from sunlit top through face and shaded side.
  const stone=['e0ecfa','a3b8d6','728aa9'], slate=['8aaccf','55759a','405c82'];
  const yellow=['fff08a','ffbf20','e38014'], red=['ff9a46','fa4d33','b73223'];
  const mint=['acfb86','4fca67','269662'], sky=['98e7ff','3c98ff','2969be'];
  // Shallow hexagonal connector with a recessed center, lit from upper left.
  const socket=(x,y,r,c)=>at(x,y,r/4,
    path('M-4 1.5L-2-.6H2.6L4.8 1.5 2.6 3.8H-2Z','193149',.16)+
    path('M-4 0H4V1.4L2 3.5H-2L-4 1.4Z',c[2])+
    path('M-4 0H2V3.5H-2L-4 1.4Z',c[1])+
    path('M-4 0L-2-2.1H2L4 0 2 2.1H-2Z',c[0])+
    path('M-2.3 0L-1.15-1.13H1.15L2.3 0 1.15 1.13H-1.15Z',c[2])+
    path('M-2.3 0L-1.15-1.13H1.15L2.3 0 1.9.4 1-.2H-1L-1.9.4Z','13254a',.42)+
    line('M-3.7 0L-1.9-1.86H1.8','fff',.56,.85));
  // Brick anchored at the near-left baseline. Local axes (1,.24), (.74,-.35).
  const brick=(x,y,w,d,h,c,n=0,m=1)=>{
    const cut=Math.min(2.4,w*.16,d*.16);
    const top=[[0,cut],[cut,0],[w-cut,0],[w,cut],[w,d-cut],[w-cut,d],[cut,d],[0,d-cut]]
      .map(([u,v])=>[u+.74*v,.24*u-.35*v-h]);
    const foot=top.slice(0,5).map(([u,v])=>[u,v+h]);
    return at(x,y,1,poly([...top.slice(0,5),...foot.slice().reverse()],c[1])+
      poly([top[3],top[4],foot[4],foot[3]],c[2])+
      path('M'+[top[2],top[3],foot[3],foot[2]].join('L')+'Z',c[2],.48)+
      poly(top,c[0])+line('M'+top.slice(0,4).join('L'),'fff',.7,.54)+
      repeat(m,j=>repeat(n,i=>{
        const u=(i+.5)*w/n,v=(j+.5)*d/m;
        return socket(u+.74*v,.24*u-.35*v-h-.9,Math.min(3.6,w/n*.35,d/m*.34),c);
      })));
  };
  const bloom=(x,y,k,petal='ff6376')=>at(x,y,k,
    shade(0,1,7,2.7)+path('M0 0Q-7 -1 -7 -6Q-1 -6 0 0M0 0Q5 -8 8 -6Q7 -1 0 0','229d5e')+
    line('M0 -2V-9','26884f',2)+
    repeat(5,i=>grp('rotate('+(i*72)+' 0 -10)',oval(0,-13,2.7,2.6,petal)))+
    oval(0,-9.5,2.9,2.5,'e09a20')+oval(0,-10.3,2.8,2.2,'fff582'));
  const tuft=(x,y,k)=>at(x,y,k,path('M0 0L-8 -7L-2 -5L-4 -12L2 -6L7 -9L6 -4L11 -5L5 0Z','349e55')+
    path('M0 0L-5 -6L1 -3L4 -7L4 -2L9 -4L4 0Z','84d954'));
  const mushroom=(x,y,k)=>at(x,y,k,shade(0,1,8,3)+rect(-3,-9,6,11,2.5,'ffdbac')+
    rect(-3,-7,4,8,1.5,'fff7d6')+oval(0,-7,8,3.5,'bf3731')+path('M-8 -7Q-7 -16 0 -16Q7 -16 8 -7Q0 -3-8 -7','ff5242')+
    oval(-3,-11,2.5,1.9,'fff')+oval(3.6,-8.9,1.8,1.5,'fff')+oval(2,-14,1.5,1,'fff'));
  function fir(x,y,k,p) {
    const layer=(base,r,h,c)=>at(0,-base,1,
      poly([[-r,-3],[r,-4],[r,0],[4,r*.31],[-r,0]],c[3])+
      poly([[-r,-3],[4,r*.31-3],[1,-h],[-5,-h-1]],c[1])+
      poly([[4,r*.31-3],[r,-4],[5,-h-2],[1,-h]],c[2])+
      poly([[-r,-3],[-5,-h-1],[1,-h],[-r*.55,0]],c[0])+
      line('M'+(-r+.6)+' -3l'+(r+3.2)+' '+(r*.31-.1),'edffae',1,.52));
    return at(x,y,k,shade(3,0,29,8)+brick(-8,1,11,12,24,['d69855','a56339','704735'])+
      line('M-6 -1v-13','deb364',1.4,.6)+layer(19,30,25,p[0])+layer(35,24,24,p[1])+
      layer(51,18,23,p[2])+socket(0,-76,5,p[2]));
  }
  function pine() {
    const light=[['6cc955','279855','187f57','18694b'],['a0e342','58c445','219753','19753d'],['cbef58','86d946','49b84d','30934f']];
    const deep=[['35bd90','169665','10745a','0e6250'],['5ad478','26bb66','16855d','0d7750'],['8bea66','45d66b','24a85d','158450']];
    return shade(80,86,69,15)+fir(131,80,.79,light)+tuft(143,85,.8)+fir(38,83,.88,light)+fir(84,87,1.04,deep)+
      brick(113,90,12,11,8,stone,1)+brick(104,94,9,8,5,slate,1)+tuft(51,91,.9)+
      bloom(135,91,.92,'fffdf5')+bloom(148,93,.65,'ffc52b')+bloom(20,85,.84,'fff')+
      tuft(25,94,.76)+mushroom(38,96,1.18)+mushroom(50,98,.73)+tuft(93,98,.84)+
      bloom(78,102,.99,'ff667d')+bloom(65,99,.77,'fff4c9')+tuft(86,104,.57);
  }
  const windowPane=(x,y)=>at(x,y,1,
    rect(-2,1,23,22,1.3,'e4a358')+rect(-2,-2,23,22,1.3,'fffaf1')+rect(0,0,19,18,1.2,'285f89')+
    rect(1,2,17,15,.5,'59c8f1')+path('M1 11L10 2H16L1 17ZM11 17L18 10V14L15 17Z','bbf6ff')+
    rect(8,0,2.8,18,0,'fffdf0')+rect(0,8,19,2.5,0,'fffdf0')+rect(-4,19,27,3,1,'ff8053'));
  function house() {
    const wall=grp('matrix(1 .24 0 1 22 76)',
      path('M0 0V-39L39 -60L78 -39V0Z','ffd887')+
      rect(0,-5,78,5,0,'d0774e')+rect(0,-39,6,34,0,'fff3d6')+rect(72,-39,6,34,0,'fff3d6')+
      path('M0 -39L39 -60L78 -39V-34L39 -54L0 -33Z','dc8b4d')+
      line('M6 -26H72M6 -13H72','ebaf67',1)+
      windowPane(13,-31)+rect(43,-35,24,35,1.5,'fffbed')+rect(45,-33,20,33,1.5,'13618b')+
      rect(46,-31,18,31,1,'1e9cad')+rect(49,-28,12,10,1.5,'125b88')+
      rect(50,-26,10,7,1,'9ef0ff')+rect(49,-11,12,8,1,'198790')+
      oval(60,-14,2.2,2.1,'a56831')+oval(59.4,-14.8,2.1,2,'ffdb48')+
      oval(39,-44,6,6,'fff9d5')+oval(39,-44,4,4,'286594')+oval(38,-45,2.5,2,'6be0ff'));
    const side=grp('matrix(.74 -.35 0 1 100 94.72)',
      rect(0,-39,52,39,0,'e9a14d')+rect(0,-39,52,7,0,'c67a3a')+rect(0,-5,52,5,0,'894e45')+
      rect(0,-39,6,34,0,'eedbbe')+rect(45,-39,7,34,0,'eedbbe')+windowPane(16,-30));
    const roof=path('M10 42L56 23L102 5L57 24Z','ffb562')+
      path('M56 23L102 5L151 36L106 54Z','fa5835')+
      path('M106 54L151 36V42L106 60Z','b33325')+
      repeat(3,j=>grp('translate('+(j*16.5)+' '+(j*10.3)+')',
        path('M56 23L102 5L118 15L72.5 33.5Z',j===0?'ff8750':'ff6540')+
        line('M57 23L101 6','ffbe6b',1.4)+line('M73 33.3L118 15.3','db4029',1.7)+
        repeat(4,i=>at(70+i*11,24.4-i*4.4,.89,grp('rotate(8)',socket(0,0,4,red))))))+
      line('M10 42L56 23L102 5L106 7','ffad55',2.6)+
      path('M10 42L56 23L106 54V60L56 29L10 48Z','bc4028')+
      path('M10 42L56 23L106 54V57L56 26L10 45Z','ff9754');
    return shade(82,85,67,15)+tuft(17,73,.93)+side+wall+roof+
      brick(106,33,11,11,17,['fffce7','fff6d3','dca568'])+brick(104,17,15,13,5,red,2)+
      brick(63,90,28,9,4,stone)+brick(57,94,28,8,4,stone)+
      tuft(116,94,.9)+bloom(127,94,.86,'fff')+bloom(138,90,.68,'ff6e7e')+
      brick(18,79,24,7,6,red)+tuft(28,75,.7)+bloom(24,77,.84,'ff6a83')+bloom(37,80,.86,'fff');
  }
  function tower(x,y,flag) {
    const wall=brick(-2,0,32,31,8,slate)+brick(0,-8,28,28,37,stone)+
      grp('matrix(1 .24 0 1 0 -8)',line('M0 -12H28M0 -24H28M9 -12V0M20 -12V-24M9 -24V-36','8da5c7',1.2)+
        rect(8,-31,12,20,5,'cbdcf4')+rect(10,-30,8,16,4,'375078')+rect(12,-26,3,12,1,'6095ba'))+
      grp('matrix(.74 -.35 0 1 28 -1.28)',line('M0 -12H28M0 -24H28M9 -12V0M20 -12V-24M9 -24V-36','617b9d',1.2)+
        rect(10,-30,8,16,4,'344c76'))+
      brick(-2,-43,32,31,7,slate)+brick(-4,-49,34,34,4,stone)+
      brick(14,-61,10,10,9,stone,1)+brick(38,-55,10,10,9,stone,1)+brick(29,-51,10,10,9,stone,1)+
      grp('translate(0 '+(flag===red?13:0)+')',line(flag===red?'M25 -71V-88':'M25 -54V-88','57436a',3)+oval(25,-88,3.2,3,'ffc634')+oval(24,-89,1,1,'fffab7')+
      path('M26 -86Q32 -87 37 -83Q43 -79 50 -81L45 -76L49 -69Q42 -67 35 -72Q31 -75 26 -74Z',flag[1])+
      path('M36 -84Q42 -79 50 -81L45 -76L49 -69Q43 -67 36 -71Z',flag[2])+
      line('M27 -85Q32 -86 36 -83','fff',1.4,.72))+
      repeat(3,i=>brick(-4+i*12,-53+i*2.88,10,10,9,stone,1));
    return at(x,y,1,wall);
  }
  function castle() {
    const gate=grp('matrix(.87 .21 0 1 46 82)',
      rect(0,-41,58,41,0,'95adcc')+rect(0,-42,58,5,0,'5779aa')+
      path('M9 0V-15A20 20 0 0 1 49 -15V0','e7f2ff')+
      path('M13 0V-15A16 16 0 0 1 45 -15V0','304c75')+
      path('M15 0V-14A14 14 0 0 1 43 -14V0','ae582d')+
      path('M16 0V-12A13 13 0 0 1 42 -12V0','ea913b')+
      line('M22 0V-23M29 0V-25M36 0V-23','a25429',1.7)+
      line('M16 -15H22M36 -15H42M16 -5H22M36 -5H42','583d42',3.4)+
      oval(29,-12,3.7,4,'814020')+oval(29,-13,3,3,'ffe96e')+
      path('M19 -47H39V-37Q39 -30 29 -26Q19 -30 19 -37Z','fff0be')+
      path('M21 -45H37V-37Q37 -32 29 -28Q21 -32 21 -37Z','3273d3')+
      path('M29 -43L31 -39L35 -38L32 -35L32 -31L29 -33L25 -31L26 -35L23 -38L27 -39Z','ffde53'));
    return shade(80,91,70,14)+tuft(129,89,.7)+tower(96,98,sky)+
      brick(43,82,54,14,40,stone)+repeat(5,i=>brick(43+i*11,42+i*2.64,8,10,8,stone,1))+
      gate+tower(12,83,red)+brick(54,96,30,7,3,slate)+
      tuft(16,87,1.02)+bloom(26,90,.7,'fff')+brick(30,93,10,8,5,stone,1)+tuft(42,96,.78)+
      bloom(134,98,.8,'fff')+tuft(116,104,.86)+bloom(107,104,.83,'ffc524');
  }
  const wheel=(x,r)=>at(x,15,r/10,oval(0,0,11.2,11.2,'172b47')+oval(0,0,9.5,9.5,'7594b1')+
    oval(-.5,-1,9,8.7,'caddf0')+oval(0,0,7,7,'446581')+oval(0,0,5.3,5.3,'2a3f59')+
    oval(0,0,3.5,3.5,'ee9923')+oval(-.6,-.9,3,3,'ffdc45'));
  function tread(x,y){
    return grp('matrix(1 .24 0 1 '+x+' '+y+')',
      rect(12,-9,90,30,14,'122c47')+path('M13 0L23 -9H89L76 0Z','536b82')+
      path('M76 0L89 -9Q102 -9 102 6Q102 14 96 18L85 27Q93 1 76 0','1d3854')+
      rect(0,0,91,30,15,'263e59')+rect(3.3,3.5,84.3,23,11.4,'122842')+
      repeat(10,i=>rect(12+i*7,0,5,2.6,.5,'637e9d')+rect(12+i*7,27.2,5,2.6,.5,'526d8d'))+
      repeat(6,i=>grp('rotate('+(i*30+15)+' 15 15)',rect(.3,13,2.5,4.5,.6,'607d9e')))+
      line('M82 2L94 -7M87 6L98 -3M90 12L101 3M90 19L101 10M87 25L98 16','536f86',2.7)+
      wheel(15,10)+wheel(35.3,8.2)+wheel(55,8.2)+wheel(75.5,10));
  }
  function rover(){
    const glass=['8bedff','2fbde4','1378b2'];
    return at(0,3,1,shade(80,88,67,15)+tread(48,32)+
      brick(16,59,87,56,15,yellow)+brick(17,43,86,55,6,yellow,8,4)+
      brick(26,37,14,36,9,slate,1,3)+
      line('M38 30L31 8','203652',2.5)+oval(31,8,3,3,'ff5946')+
      brick(42,39,40,39,20,['fff47a','293e58','1d3655'])+
      grp('matrix(1 .24 0 1 42 19)',rect(3,1,34,17,1.6,glass[1])+
        path('M3 10L11 1H20L5 18H3ZM20 18L33 1H37V5L26 18Z','a0f7ff')+
        rect(14,0,3.4,20,0,'21405e')+rect(0,0,3.5,20,0,'ffc21d'))+
      path('M82 28.6L111 15L120 33L92 48Z','1d3953')+
      path('M85 29L110 17L117 32L93 44Z','29b8e9')+
      path('M91 27L99 23L99 41L94 43L91 36Z','a4f2ff')+
      path('M106 20L110 18L112 22L112 35L106 38Z','71deed')+
      line('M83 29L92 48','ffb515',3.8)+
      brick(39,20,45,42,4,yellow,4,3)+
      brick(64,13,10,12,5,red,1)+
      brick(92,49,12,40,5,yellow,1,3)+
      grp('matrix(.74 -.35 0 1 103 79.88)',
        rect(0,-19,56,18,1,'ed8b13')+rect(5,-15,46,12,2,'233e5c')+
        repeat(3,i=>rect(20,-13+i*3.6,16,1.5,.7,'688297'))+
        repeat(2,i=>rect(7+i*32,-13,10,8,1.3,'fffbb6')+rect(8+i*32,-13,8,4,1.2,'fff'))+
        rect(-2,-1,61,6,1.8,'425671')+rect(0,0,57,2,.6,'a6bfd6'))+
      grp('matrix(1 .24 0 1 16 59)',rect(1,-12,81,9,1,'ffb709')+
        repeat(3,i=>path('M'+(8+i*8)+' -4l5 -8h4l-5 8Z','384b5f'))+
        rect(42,-12,19,9,1,'e3900a')+rect(44,-11,15,6,1,'ffd737')+
        rect(71,-11,8,5,1,'fc5731'))+
      tread(11,51)+brick(9,51,83,8,5,yellow,7));
  }
  function cat(i=0){
    const palettes=[
      ['ffec8d','ffac26','d86219','ad4011','99ffee'],
      ['93efff','3eaeff','2a68c5','254f9d','f2ffff'],
      ['ffbbd9','ff73a2','da3971','ac305f','fffab9']
    ];
    const c=palettes[i]||palettes[0];
    const ear=path('M20 42L17 16Q17 5 27 9L49 27Z',c[3])+
      path('M20 39L18 13Q18 4 27 8L48 25Z',c[1])+
      path('M24 35L23 15L42 29Z','ffefe7')+path('M27 32L26 21L38 28Z','ff8586')+
      line('M20 21V12Q20 7 26 10L39 19',c[0],2);
    const paw=rect(23,89,27,21,9,c[3])+rect(23,86,27,20,9,'fff4d4')+rect(24,86,25,15,8,'fffdf5')+
      line('M32 105V99M41 105V99','e9c79f',2.5);
    const mirror=s=>grp('translate(120 0) scale(-1 1)',s);
    const eye=oval(43,57,5.4,8,c[4])+oval(41.5,53.7,2.1,2.25,'fff');
    const smile=line('M36 59Q43 47 50 59',c[4],4.3);
    const bow=path('M90 25Q69 5 71 27Q70 41 89 32Q105 47 109 29Q113 12 90 25Z','c82f62')+
      path('M90 24Q69 2 71 24Q70 38 89 29Q106 44 109 26Q113 9 90 24Z','ff4f6b')+
      line('M75 22L84 26M102 23L95 27','ffb89f',2.6)+oval(90,27,6.4,6.4,'f7a219')+oval(89,25,6,6,'ffdf59');
    return svg(120,120,shade(60,106,48,9)+
      line('M70 92Q99 104 108 79',c[3],12)+line('M70 90Q99 101 108 77',c[1],12)+line('M106 81L109 74','fff4dc',11)+
      rect(30,68,60,39,17,c[2])+rect(31,69,58,34,14,c[1])+
      rect(43,76,34,30,12,'ffedc9')+rect(40,77,40,12,4,c[3])+
      oval(60,89,9,9,c[3])+oval(60,87,9,9,'ffda4b')+oval(57,84,3,2,'fff5b2')+rect(58.5,88,3,8,1,'e08229')+
      ear+mirror(ear)+socket(60,20,8,c)+
      rect(10,43,100,21,7,c[3])+rect(10,41,100,19,7,c[1])+
      rect(15,26,90,57,22,c[3])+rect(15,22,90,57,22,c[2])+rect(15,21,90,53,22,c[1])+
      line('M20 40Q23 23 40 23H79Q96 23 100 40',c[0],3)+
      repeat(3,j=>rect(48+j*9,21,j===1?6:5,j===1?11:8,2,c[2]))+
      rect(21,33,78,43,18,'fff7df')+rect(24,35.5,72,37,16,'132744')+
      rect(25,37,70,33,15,'203b61')+
      path('M28 49Q31 39 41 39H79Q89 39 92 49Q57 42 28 49','436487')+
      oval(33,63,4,2.35,'fc8394')+oval(87,63,4,2.35,'fc8394')+
      (i===2?smile+mirror(smile):i===1?eye+mirror(line('M37 54L47 57L37 60',c[4],4)):eye+mirror(eye))+
      line('M54 61Q56 66 60 61Q64 66 66 61','fff9e6',2.25)+
      path('M57 56Q60 55 63 56L60 60Z','ffb5b9')+(i===2?bow:'')+paw+mirror(paw));
  }
  const scenes={pine,house,rover,castle};
  function spot(kind){return svg(160,112,(scenes[kind]||pine)());}
  globalThis.SeekArt={spot,cat};
})();
