// PROTOTYPE - NOT FOR PRODUCTION
/* ================= Director's cut: before the title =================
   The night it happened. Nobody dies in the picture: horses, fire, and one man at the door. */
let raiding = false;
function raid(then) {
  raiding = true; const at3 = (x,z) => inside(toFlat(x,z)), face3 = (f,x,z) => { const q = toFlat(x,z); f.yaw = atan2(q[0]-f.p[0],q[2]-f.p[2]); }; P.kneel = false; P.p = at3(96,30);
  [[163,30],[171,25],[178,31],[186,27]].forEach((q,k) => { const f = GANG[k]; fill(f,rider3(),at3(...q)); f.yaw = atan2(P.p[0]-f.p[0],P.p[2]-f.p[2])+[-.05,.04,.12,-.06][k]; Object.assign(f.horse,{ go:'flee', t:0, sp:5 }); f.v = [sin(f.yaw)*6,0,cos(f.yaw)*6]; });
  E.p = toFlat(154.6,22); HOME[0] = E.p[0]; HOME[2] = E.p[2]; face3(E,150,30); E.st = 'wait'; E.warm = -99; E.b = null; if (E.hp <= 0) E.hp = 1;
  hold2 = [[E,[...E.p]]]; for (const [x,z,h,s] of [[157,7,1.3,2.4],[164,12,1.5,2.7]]) { const q = toFlat(x,z); torch(s,() => raiding ? [q[0],h,q[2]] : null); } for (const k of [0,1]) { const f = GANG[k]; torch(.5,() => raiding && f.horse ? at(frame(f.p,[sin(f.yaw),0,cos(f.yaw)]),[-.55,1.75,.2]) : null); }
  sound('roar'); line(1,line(0,.8,.6)+.8,.6); const w = toFlat(157.5,17.5);
  show2([{ eye:[129,2.4,37], eye2:[128,2.6,38], at:[156,6.4,20], at2:[152,6,22], d:5, say:`Last night. ${GIRL} had been singing.`, fov:.60 },{ eye:[147,2.2,33.5], eye2:[148.4,2.2,31.4], at:[156,5.6,18.5], d:4.2, say:`${BOSS}: The girl who sang. Bring her to me. Burn the rest.`, fov:.5 },{ eye:[153.4,3.6,22.8], eye2:[154.2,3.7,21.8], at:[157.6,4.3,16.4], d:3.4, say:`${BOSS}: Leave the farmer a sword. I like it when they come after me.`, fov:.36 }],
    () => { raiding = false; loose3.length = 0; for (const f of GANG) { f.horse = null; away(f); f.b = null; } away(E); E.b = null; DEMO.sky?.('Dawn'); then(); });
}
