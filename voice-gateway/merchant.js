import { initializeApp } from 'firebase-admin/app';
import { getFirestore } from 'firebase-admin/firestore';
import { processRequest } from './payments.js';
const {MERCHANT_OWNER:owner,RAZORPAY_KEY_ID:id,RAZORPAY_KEY_SECRET:secret}=process.env;
if(!/^[a-zA-Z0-9_-]{8,128}$/.test(owner||'')||!id?.startsWith('rzp_live_')||!secret) throw Error('Configure a single live merchant');
initializeApp();
const db=getFirestore();
const org=db.doc('businessDesks/'+owner);
async function api(path,body){
 const res=await fetch('https://api.razorpay.com/v1/payments/qr_codes'+path,{
   method:body?'POST':'GET',redirect:'error',signal:AbortSignal.timeout(12000),
   headers:{Authorization:'Basic '+Buffer.from(id+':'+secret).toString('base64'),'Content-Type':'application/json'},
   body:body?JSON.stringify(body):undefined});
 if(!res.ok) throw Error('provider unavailable');
 return res.json();
}
for(;;){
 try{
   await org.collection('settings').doc('provider').set({activeUntil:Date.now()+60000});
   const docs=await org.collection('qrRequests').where('state','in',['new','waiting']).get();
   for(const doc of docs.docs){
     try{await processRequest(db,owner,doc.ref,api);}
     catch{console.error('Check payment request',doc.id);}
   }
 }catch{console.error('Payment service unavailable');}
 await new Promise(resolve=>setTimeout(resolve,10000));
}
