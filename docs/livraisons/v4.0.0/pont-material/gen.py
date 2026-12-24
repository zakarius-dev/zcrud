"""Produit un pont de thème champ par champ. usage: gen.py old|new > fichier (type d'arrivée)."""
import re,os,sys
from types_ import ctor,F,M,C
to=sys.argv[1]; S,D=('modern','legacy') if to=='old' else ('legacy','modern')
decl={}
for f in os.listdir(F):
    if f.endswith('.dart'):
        for m in re.finditer(r'^(enum|(?:abstract |final |base |mixin |sealed )*class|typedef) (\w+)',open(F+f).read(),re.M): decl[m.group(2)]=m.group(1).split()[-1]
perte=[]
def conv(t,e,ctx):
    n=t.rstrip('?'); nul=t.endswith('?')
    m=re.match(r'WidgetStateProperty<(.+?)\??>$',n)
    if m:
        inner=m.group(1)
        if inner not in decl or inner=='Icon': return e
        perte.append(ctx+' : '+t); return None
    if n not in decl or n in('ButtonLayerBuilder',): return e
    if n in C: return f'{e} == null ? null : _{n[0].lower()+n[1:]}({e}!)' if nul else f'_{n[0].lower()+n[1:]}({e})'
    if decl[n]=='enum': return f'{e} == null ? null : {D}.{n}.values.byName({e}!.name)' if nul else f'{D}.{n}.values.byName({e}.name)'
    if n=='VisualDensity': return f'{e} == null ? null : {D}.VisualDensity(horizontal: {e}!.horizontal, vertical: {e}!.vertical)'
    if n=='InputBorder': return f'_bord({e})'
    if n=='FloatingLabelAlignment':
        x=f'({e} == {S}.FloatingLabelAlignment.center ? {D}.FloatingLabelAlignment.center : {D}.FloatingLabelAlignment.start)'
        return f'{e} == null ? null : {x}' if nul else x
    if n=='InteractiveInkFeatureFactory': return f'_encre({e})'
    perte.append(ctx+' : '+t); return None
out=[]
for c in C:
    if c=='SliderThemeData' : pass
    a=ctor(F,c); b=ctor(M,c); src=b if to=='old' else a
    L=[]
    for k,v in a.items():
        if k not in b: continue
        if v=='??': v={'style':'MenuStyle?','color':None}.get(k)
        if v is None: continue
        r=conv(v,'t.'+k,c+'.'+k)
        if r is None: continue
        L.append(f'      {k}: {r},')
    out.append(f'{D}.{c} _{c[0].lower()+c[1:]}({S}.{c} t) => {D}.{c}(\n'+'\n'.join(L)+'\n    );')
CS=[k for k in ctor(F,'ColorScheme') if k not in('background','onBackground','surfaceVariant')]
TT=[k for k in ctor(F,'TextTheme')]
comp={}
s=open(F+'theme_data.dart').read()
fac=s[s.index('  factory ThemeData({'):]; fac=fac[:fac.index('}) {')]
for m in re.finditer(r'(\w+ThemeData)\? (\w+)',fac):
    if m.group(1) in C: comp[m.group(2)]=m.group(1)
comp.update(inputDecorationTheme='InputDecorationThemeData',appBarTheme='AppBarThemeData')
cols=[k for k in re.findall(r'^    Color\? (\w+)',fac,re.M) if k not in('colorSchemeSeed','dialogBackgroundColor','indicatorColor')]
def acc(k): return 't.'+k
b=[]
b.append(f'/// Thème {D} équivalent à [t].\n{D}.ThemeData {"ancienTheme" if to=="old" else "nouveauTheme"}({S}.ThemeData t) => {D}.ThemeData(\n      useMaterial3: t.useMaterial3,\n      platform: t.platform,\n      applyElevationOverlayColor: t.applyElevationOverlayColor,\n      visualDensity: {D}.VisualDensity(horizontal: t.visualDensity.horizontal, vertical: t.visualDensity.vertical),\n      materialTapTargetSize: {D}.MaterialTapTargetSize.values.byName(t.materialTapTargetSize.name),\n      splashFactory: _encre(t.splashFactory),\n      iconTheme: t.iconTheme,\n      primaryIconTheme: t.primaryIconTheme,\n      textTheme: _texte(t.textTheme),\n      primaryTextTheme: _texte(t.primaryTextTheme),\n      colorScheme: {D}.ColorScheme(\n        brightness: t.colorScheme.brightness,\n'+'\n'.join(f'        {k}: t.colorScheme.{k},' for k in CS if k!='brightness')+'\n      ),\n'+'\n'.join(f'      {k}: t.{k},' for k in cols)+'\n'+'\n'.join(f'      {k}: _{v[0].lower()+v[1:]}(t.{k}),' for k,v in comp.items())+f'''
      extensions: t.extensions.values.whereType<{D}.ThemeExtension<dynamic>>(),
    );''')
b.append(f'{D}.TextTheme _texte({S}.TextTheme t) => {D}.TextTheme(\n'+'\n'.join(f'      {k}: t.{k},' for k in TT)+'\n    );')
b.append(f'''{D}.InputBorder? _bord({S}.InputBorder? b) => switch (b) {{
      null => null,
      final {S}.OutlineInputBorder o => {D}.OutlineInputBorder(borderSide: o.borderSide, borderRadius: o.borderRadius, gapPadding: o.gapPadding),
      final {S}.UnderlineInputBorder u => {D}.UnderlineInputBorder(borderSide: u.borderSide, borderRadius: u.borderRadius),
      _ => {D}.InputBorder.none,
    }};''')
b.append(f'''{D}.InteractiveInkFeatureFactory? _encre({S}.InteractiveInkFeatureFactory? f) => f == null
    ? null
    : f == {S}.NoSplash.splashFactory
        ? {D}.NoSplash.splashFactory
        : f == {S}.InkRipple.splashFactory
            ? {D}.InkRipple.splashFactory
            : f == {S}.InkSplash.splashFactory
                ? {D}.InkSplash.splashFactory
                : f == {S}.InkSparkle.splashFactory
                    ? {D}.InkSparkle.splashFactory
                    : null;''')
used=set(re.findall(r' _(\w+)\(', '\n'.join(b)))
print("// Fichier produit par gen.py (sonde).\n// ignore_for_file: deprecated_member_use, unused_element\nimport 'package:flutter/material.dart' as legacy;\nimport 'package:material_ui/material_ui.dart' as modern;\n")
print('\n\n'.join(b+out))
print(f"\n/// Décoration de champ {D} équivalente à [t].\n{D}.InputDecoration {'ancienneDecoration' if to=='old' else 'nouvelleDecoration'}({S}.InputDecoration t) => _inputDecoration(t);")
sys.stderr.write('PERTES:\n'+'\n'.join(perte)+'\n')
