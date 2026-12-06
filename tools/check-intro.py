"""Static checks for scripts/intro.ps1 (no PowerShell needed): pure ASCII, balanced brackets, font
row widths, and no local variable shadowing a global that functions read. PowerShell names are
case-insensitive, so e.g. a local $e silently replaces the ESC character $E (this broke v3-v5).
Usage: python3 tools/check-intro.py [scripts/intro.ps1]"""
import re,sys
s=open(sys.argv[1] if len(sys.argv)>1 else 'scripts/intro.ps1').read()
assert s.isascii(), 'non-ASCII'
vt=s.count('$E[')
for o,c in ('{}','()'): assert s.count(o)==s.count(c),(o,s.count(o),s.count(c))
assert s.count('[')-vt==s.count(']'),'brackets'
font=dict(re.findall(r"^\s+([A-Z]) = (.+)$",s,re.M))
for k,v in font.items():
    rows=re.findall(r"'([^']*)'",v)
    assert len(rows)==6 and len({len(r) for r in rows})==1, f'font {k}: rows differ in width'
top=[];d=0
for line in s.splitlines():
    if d==0: top+=[m.lower() for m in re.findall(r'\$(\w+)\s*=(?!=)',line)]
    d+=line.count('{')-line.count('}')
G=set(top)|{'e','w','h'}
funcs={}
for m in re.finditer(r'^function (\w+)(?:\(([^)]*)\))?\s*\{',s,re.M):
    i=m.end();k=1
    while k: k+={'{':1,'}':-1}.get(s[i],0);i+=1
    body=s[m.end():i]; params=m.group(2) or ''
    loc={x.lower() for x in re.findall(r'\$(\w+)',params)}
    loc|={x.lower() for x in re.findall(r'(?<![\w:])\$(\w+)\s*(?:=(?!=)|\+=|--|\+\+)',body)}
    loc|={x.lower() for x in re.findall(r'(?:foreach|for)\s*\(\s*\$(\w+)',body)}
    reads={x.lower() for x in re.findall(r'(?<![\w:])\$(\w+)',body)}-loc-{'null','true','false','_','matches','env','host','psversiontable','executioncontext'}
    funcs[m.group(1)]=(loc,reads&G)
readG=set().union(*(r for _,r in funcs.values()))
bad=sorted((f,sorted(l&readG)) for f,(l,_) in funcs.items() if l&readG)
print('shadowing: '+(str(bad) if bad else 'none')+f'  ({len(funcs)} functions, {len(font)} glyphs)')
sys.exit(1 if bad else 0)
