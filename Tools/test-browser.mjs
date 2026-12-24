// Run the shipped script in memory with a simulated frame clock and wrapped lines.
import { readFileSync } from 'node:fs'
import { runInNewContext } from 'node:vm'
import assert from 'node:assert/strict'
const html = readFileSync(new URL('../Windows/Notchpick.html', import.meta.url), 'utf8')
const program = html.split('<script>')[1].split('</script>')[0]
const nodes = new Map()
function node() {
  return {style:{},value:'',textContent:'', children:[],append(...args){this.children.push(...args)},
    replaceChildren(){this.children=[]},focus(){},querySelectorAll(){
      return this.children.flatMap(f=>f.children.flatMap(p=>p.children.filter(x=>typeof x==='object')))
        .map((span,i)=>({...span,offsetTop:Math.floor(i/6)*40}))
    }}
}
function get(id){if(!nodes.has(id))nodes.set(id,node());return nodes.get(id)}
let time=0,frame
const ctx={assert,performance:{now:()=>time},document:{getElementById:get,createDocumentFragment:node,createElement:node},
  getComputedStyle:()=>({lineHeight:'40'}),ResizeObserver:class {observe(){}},
  window:{addEventListener(){},requestAnimationFrame(fn){frame=fn;return 1},cancelAnimationFrame(){frame=null}}}
const run=code=>runInNewContext(code,ctx)
get('speed').value='140'
get('script').value='[Look up]\n\nHello there'
run(program)
assert.equal(run('words'),2)
get('script').value='  [Pause] '
get('script').oninput()
assert.equal(get('play').disabled,true)
for(const hz of [60,120])for(const speed of [60,140,300]){
 get('speed').value=String(speed)
 get('script').value='word '.repeat(400)
 get('script').oninput()
 get('delay').checked=true
 run('toggle()')
 time+=2999;frame();assert.equal(run('position'),0)
 time++;frame()
 for(let i=0;i<60*hz;i++){time+=1000/hz;frame()}
 assert.ok(Math.abs(run('position')-speed)<0.00001)
 run('seek(-1)')
 const place=run('position')
 time+=300;frame();assert.equal(run('position'),place)
 run('toggle()');assert.equal(frame,null)
 run('reset()');assert.equal(run('position'),0)
}
get('script').value='one two'
get('script').oninput()
get('delay').checked=false
run('toggle()')
for(let n=0;frame&&n<100;n++){time+=16;frame()}
assert.equal(run('phase'),'Done')
console.log('Browser logic passed. Cues, blank input, countdown, 6 pacing trials, seek, pause, reset and completion.')
