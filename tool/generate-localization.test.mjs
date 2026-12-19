import test from 'node:test';
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {validateMessages,renderMessages,localizationTokens,generateLocalization,checkMessageReferences,findDirectEnglishLabels} from './generate-localization.mjs';
const valid=()=>({sample:{en:'Count {p0}',am:'ቁጥር {p0}',placeholders:['p0'],review:'draft'}});
test('the actual generated catalog is complete and has no token drift',async()=>{
 const result=await generateLocalization({check:true});assert.deepEqual(result.locales,['en','am']);assert.ok(result.messages>0);
 assert.ok(await checkMessageReferences()>0);
});
for(const [name,change]of [
 ['missing locale',v=>delete v.sample.am],['empty locale',v=>v.sample.am=''],
 ['extra locale',v=>v.sample.fr='Count'],['unknown review',v=>v.sample.review='approved-by-agent'],
 ['missing count',v=>v.sample.am='ቁጥር'],['extra count',v=>v.sample.am='ቁጥር {p0} {p1}'],
 ['invalid placeholder',v=>v.sample.en='Count {name}'],['duplicate declaration',v=>v.sample.placeholders=['p0','p0']],
 ['uncanonical declaration',v=>v.sample.placeholders=['p1']],['oversized label',v=>v.sample.en='x'.repeat(8001)],
 ['review without evidence',v=>v.sample.review='reviewed'],
])test(`rejects ${name}`,()=>{const v=valid();change(v);assert.throws(()=>validateMessages(v));});
test('synthetic review metadata must match the exact wording and actual calendar date',()=>{
 const v=valid();v.sample.review='reviewed';
 v.sample.reviewEvidence={reviewer:'synthetic-test-only',reference:'test-fixture-not-a-real-review',reviewedAt:'2026-12-18T00:00:00Z',contentSha256:createHash('sha256').update(v.sample.en+'\0'+v.sample.am).digest('hex')};
 validateMessages(v);v.sample.en='Changed {p0}';assert.throws(()=>validateMessages(v),/stale/);
 v.sample.reviewEvidence.contentSha256=createHash('sha256').update(v.sample.en+'\0'+v.sample.am).digest('hex');
 v.sample.reviewEvidence.reviewedAt='2026-02-31T00:00:00Z';assert.throws(()=>validateMessages(v),/calendar/);
});
test('format checking preserves literal spaces and rejects altered wording',()=>{
 const source=renderMessages(valid());
 assert.equal(localizationTokens(source),localizationTokens(source.replaceAll('\n','\r\n').replace('const fidelMessages','const\n fidelMessages')));
 assert.notEqual(localizationTokens(source),localizationTokens(source.replace('Count {p0}','Count  {p0}')));
});
test('new direct English UI labels require a bilingual catalog entry',()=>{
 assert.deepEqual(findDirectEnglishLabels('Text("Retry"); tooltip:\n "Open report"'),['Retry','Open report']);
 assert.deepEqual(findDirectEnglishLabels("Text(strings.message('retry')); Text('ሀ'); Text('0 / $count');"),[]);
});
