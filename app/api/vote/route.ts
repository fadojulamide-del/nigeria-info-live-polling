import { NextResponse } from 'next/server';
import { getAdminClient } from '@/lib/supabase';
export async function POST(req: Request){
 try { const body=await req.json(); const {pollId,voterId,audience,answer}=body||{};
 if(!pollId||!voterId||!['venue','online'].includes(audience)||!answer) return NextResponse.json({ok:false,message:'Missing or invalid vote details.'},{status:400});
 const db=getAdminClient(); const {data,error}=await db.rpc('cast_vote',{p_poll_id:pollId,p_voter_id:voterId,p_audience:audience,p_answer:answer});
 if(error)return NextResponse.json({ok:false,message:'Unable to record vote.'},{status:400});
 return NextResponse.json(data);
 } catch { return NextResponse.json({ok:false,message:'Invalid request.'},{status:400}); }
}
