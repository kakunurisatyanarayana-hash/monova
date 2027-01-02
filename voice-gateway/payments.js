// One worker per merchant. Credentials never go to Flutter.
function validQr(qr, amount) {
  return Number.isSafeInteger(amount) && amount > 0 &&
    qr?.payment_amount === amount && qr.fixed_amount === true &&
    qr.type === 'upi_qr' && qr.usage === 'single_use';
}

export function captured(qr, list, amount) {
  if (!validQr(qr, amount) || !Array.isArray(list?.items)) return null;
  // Do not hide a second capture by filtering out its amount or currency first.
  const rows = list.items.filter(p => p?.status === 'captured' || p?.captured === true);
  if (rows.length !== 1) return null;
  const p = rows[0];
  return p.status === 'captured' && p.captured === true &&
    p.amount === amount && p.currency === 'INR' && p.method === 'upi' &&
    p.amount_refunded === 0 && !p.refund_status &&
    typeof p.id === 'string' && /^pay_[a-zA-Z0-9]+$/.test(p.id) &&
    typeof p.acquirer_data?.rrn === 'string' && /^\d{12}$/.test(p.acquirer_data.rrn)
    ? p : null;
}

export async function processRequest(db, owner, ref, api) {
  const doc = await db.runTransaction(async tx=>{
    const row=(await tx.get(ref)).data();
    if (!row || !['new','waiting'].includes(row.state)) return;
    if (row.state==='new') {
      if (!Number.isSafeInteger(row.amount)||row.amount<=0) return;
      // Never reissue automatically after an unknown provider response.
      tx.update(ref,{state:'creating'});
    }
    return row;
  });
  if (!doc) return;
  if (doc.state==='new') {
    const qr=await api('',{type:'upi_qr',name:'MONOVA',usage:'single_use',fixed_amount:true,
      payment_amount:doc.amount,close_by:Math.floor(Date.now()/1000)+900,notes:{ticket:ref.id}});
    if (!/^qr_[a-zA-Z0-9]+$/.test(qr.id)||!qr.image_url?.startsWith('https://rzp.io/i/')||
       !validQr(qr,doc.amount)||qr.notes?.ticket!==ref.id) throw Error('invalid QR response');
    await db.runTransaction(async tx=>{
      const current=(await tx.get(ref)).data();
      if (current?.state==='creating' && current.amount===doc.amount) {
        tx.update(ref,{state:'waiting',qr:qr.id,url:qr.image_url});
      }
    });
    return;
  }
  if (!/^qr_[a-zA-Z0-9]+$/.test(doc.qr)) throw Error('invalid QR');
  const qr=await api('/'+doc.qr);
  if (qr.id!==doc.qr||qr.notes?.ticket!==ref.id||!validQr(qr,doc.amount)) throw Error('wrong order');
  if (!doc.image && doc.url?.startsWith('https://rzp.io/i/')) {
    try{
      const image=await fetch(doc.url,{signal:AbortSignal.timeout(10000)});
      const bytes=Buffer.from(await image.arrayBuffer());
      if(image.ok && image.headers.get('content-type')?.startsWith('image/') && bytes.length<600000)
        await ref.update({image:bytes.toString('base64')});
    }catch{ /* Continue checking for captured payments and retry the image later. */ }
  }
  const payments=await api('/'+doc.qr+'/payments');
  const result=captured(qr,payments,doc.amount);
  if (!result) {
    // Only a confirmed empty QR can be released for manual reconciliation.
    // A slower poll must never downgrade a captured payment.
    if (qr.status==='closed' && qr.payments_amount_received===0 &&
        qr.payments_count_received===0 && Array.isArray(payments?.items) &&
        payments.items.every(p=>p?.status==='failed' && p.captured===false)) {
      await db.runTransaction(async tx=>{
        const current=(await tx.get(ref)).data();
        if (current?.state==='waiting' && current.qr===qr.id && current.amount===doc.amount) {
          tx.update(ref,{state:'review'});
        }
      });
    }
    return;
  }
  const claim=db.doc('paymentReceipts/'+result.id);
  await db.runTransaction(async tx=>{
    const latest=(await tx.get(ref)).data();
    if (latest?.state!=='waiting'||latest.qr!==qr.id||latest.amount!==doc.amount) return;
    if ((await tx.get(claim)).exists) throw Error('already used');
    tx.create(claim,{owner,bill:ref.id,amount:doc.amount,qr:qr.id});
    tx.update(ref,{state:'captured',payment:result.id,rrn:result.acquirer_data.rrn});
  });
}
