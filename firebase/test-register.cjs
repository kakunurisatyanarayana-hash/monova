// Run against the Firestore emulator only. See BUSINESS_REGISTER.md.
const assert=require('node:assert/strict')
const root='projects/demo-monova/databases/(default)/documents'
const base='http://127.0.0.1:8796/v1/'+root
const owner='owner'+Date.now(),staff='staff123456',other='other123456'
const path='businessDesks/'+owner
function token(uid){
 const b=v=>Buffer.from(JSON.stringify(v)).toString('base64url')
 return b({alg:'none',typ:'JWT'})+'.'+b({sub:uid,user_id:uid,aud:'demo-monova',iss:'https://securetoken.google.com/demo-monova',email_verified:true,iat:Math.floor(Date.now()/1000),exp:Math.floor(Date.now()/1000)+3600,firebase:{sign_in_provider:'password'}})+'.'
}
function update(id,obj){
 const fields=Object.fromEntries(Object.entries(obj).map(([k,v])=>[k,typeof v==='boolean'?{booleanValue:v}:typeof v==='string'?{stringValue:v}:{integerValue:v}]))
 return {update:{name:root+'/'+id,fields},updateTransforms:[{fieldPath:'at',setToServerValue:'REQUEST_TIME'}]}
}
async function check(uid,action,expected,desc){
 let res=await fetch(base+(typeof action==='string'?'/'+action:':commit'),{headers:{authorization:'Bearer '+token(uid),'content-type':'application/json'},...(typeof action==='string'?{}:{method:'POST',body:JSON.stringify({writes:action})})})
 if(res.status!==expected)console.log((await res.text()).slice(0,700))
 assert.equal(res.status,expected,desc)
 console.log('PASS',desc)
}
async function run(){
 const grant=(role,section='fees')=>[update(path+'/members/'+staff,{role,section})]
 const a={id:'receipt000001',key:'A01',actor:staff,desk:'fees',label:'A01',task:'charge',amount:5000,paid:0,units:0,balance:5000,delta:0,note:'school',rev:1,prior:'',pay:'none',state:'free'}
 const head=x=>path+'/'+x.desk+'/current/items/'+x.key
 const event=x=>path+'/'+x.desk+'/log/events/'+x.id
 const writes=x=>[update(head(x),x),update(event(x),x)]
 await check(other,grant('operator'),403,'non-owner grant blocked')
 await check(owner,grant('viewer'),200,'owner grants viewer')
 await check(staff,writes(a),403,'viewer cannot collect')
 await check(owner,grant('operator'),200,'operator assigned')
 const live=path+'/fees/live'
 const role=r=>[update(path+'/members/'+staff,{role:r,section:'fees',live:true})]
 const batch=(actor,version,op)=>[update(live,{body:'{}',actor,version,op}),update(live+'/changes/'+op,{actor,version})]
 await check(owner,batch(owner,1,'abcdefghijk1'),200,'owner seeds native workspace')
 await check(staff,live,403,'legacy role has no full record access')
 await check(owner,role('viewer'),200,'explicit full access grant')
 await check(staff,live,200,'full viewer reads')
 await check(staff,batch(staff,2,'abcdefghijk2'),403,'viewer cannot change native records')
 await check(owner,role('operator'),200,'live operator grant')
 await check(staff,batch(staff,2,'abcdefghijk2').slice(0,1),403,'missing audit')
 await check(staff,batch(staff,2,'abcdefghijk2'),200,'operator edits native record')
 await check(staff,batch(staff,2,'abcdefghijk3'),403,'stale workspace edit')
 await check(other,live,403,'unrelated user cannot see full records')
 await check(staff,path+'/rooms/live',403,'wrong section blocked')
 await check(staff,[{delete:root+'/'+live}],403,'workspace cannot be deleted')
 await check(staff,writes(a).slice(0,1),403,'no change without audit')
 await check(staff,writes(a),200,'initial fee')
 await check(staff,event(a),200,'operator reads own section')
 await check(other,event(a),403,'cross-organization read rejected')
 await check(staff,writes(a),403,'replay denied')
 const b={...a,task:'collect',amount:3000,id:'receipt000002',paid:3000,delta:3000,balance:2000,pay:'cash',prior:a.id,rev:2}
 await check(staff,writes({...b,balance:-1}),403,'negative balance rejected')
 await check(staff,writes({...b,actor:owner}),403,'spoofed actor rejected')
 await check(staff,writes(b),200,'partial payment')
 await check(staff,writes({...b,id:'receipt000003'}),403,'stale counter rejected')
 await check(owner,[{delete:root+'/'+event(b)}],403,'receipt cannot be deleted')
 const link=path+'/fees/links/records/record1'
 const ref=update(link,{label:'Class 4',value:2000,other:3000,status:'student'})
 await check(owner,[ref],200,'owner links existing source')
 await check(staff,link,200,'assigned staff can read link')
 await check(other,link,403,'other organization cannot read link')
 await check(staff,[ref],403,'operator cannot overwrite source')
 await check(staff,[{delete:root+'/'+link}],403,'operator cannot unlink')
 await check(staff,writes({...b,originalAt:1000,id:'receipt000003',amount:1000,balance:1000,delta:1000,paid:4000,rev:3,prior:b.id}),403,'operator cannot backdate')
 const settings=path+'/settings/restaurant'
 const merchant=update(settings,{name:'Demo',upi:'test@bank',gstin:''})
 delete merchant.updateTransforms
 await check(owner,[merchant],200,'owner configures merchant')
 await check(staff,[merchant],403,'staff cannot redirect payments')
 await check(other,settings,403,'merchant isolated')
 await check(owner,grant('revoked'),200,'access revoked')
 await check(staff,event(b),403,'revoked access blocked')
 await check(staff,live,403,'revoked live access')
 await check(staff,link,403,'revoked link read blocked')
 await check(owner,[{delete:root+'/'+link}],200,'owner can unlink')
 for(const [desk,task,amount,units,balance,delta,pay,state] of [['stock','receive',100,4,4,-100,'upi','free'],['rooms','reserve',0,0,0,0,'none','reserved'],['tables','order',100,0,100,0,'none','open']]){
 const row={...a,actor:owner,desk,task,amount,units,balance,delta,pay,state}
 await check(owner,writes(row),200,desk+' owner transaction')
 await check(staff,event(row),403,desk+' restricted read')
 }
}
run().catch(e=>{console.error(e);process.exitCode=1})
