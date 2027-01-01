import test from 'node:test';
import assert from 'node:assert/strict';
import {captured,processRequest} from './payments.js';
const qr={id:'qr_abc',fixed_amount:true,payment_amount:15000,type:'upi_qr',usage:'single_use',notes:{ticket:'sale-123'}};
const paid={id:'pay_a1',amount:15000,captured:true,status:'captured',currency:'INR',method:'upi',amount_refunded:0,acquirer_data:{rrn:'123456789012'}};
test('amount, currency, UPI, RRN, status, refunds and single-use checks',()=>{
 assert.equal(captured(qr,{items:[paid]},15000),paid);
 for(const change of [{status:'authorized'},{captured:false},{currency:'USD'},{amount:15001},{amount_refunded:1},{refund_status:'partial'},{method:'cash'},{acquirer_data:{rrn:'bad'}}]){
  assert.equal(captured(qr,{items:[{...paid,...change}]},15000),null);
 }
 assert.equal(captured({...qr,usage:'multiple_use'},{items:[paid]},15000),null);
 assert.equal(captured(qr,{items:[paid,paid]},15000),null);
});
test('refuse mismatched ticket and a reused payment, commit valid capture once',async()=>{
 const ref={id:'sale-123'}, claim={};
 let state={state:'waiting',qr:qr.id,amount:15000},used=false;
 const db={doc:()=>claim,runTransaction:fn=>fn({
  get:async r=>r===ref?{data:()=>state}:{exists:used},
  create:()=>{used=true;},update:(_,data)=>{state={...state,...data};}
 })};
 const api=async path=>path.endsWith('/payments')?{items:[paid]}:qr;
 await assert.rejects(processRequest(db,'owner',ref,async()=>({...qr,notes:{ticket:'other'}})),/wrong order/);
 await processRequest(db,'owner',ref,api);
 assert.equal(state.state,'captured');
 state.state='waiting';
 await assert.rejects(processRequest(db,'owner',ref,api),/already used/);
});