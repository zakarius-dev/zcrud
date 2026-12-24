import re,os
F='/home/zakarius/flutter/packages/flutter/lib/src/material/'
M=os.path.expanduser('~/.pub-cache/hosted/pub.dev/material_ui-1.14.0/lib/src/')
def ctor(root,cls):
    import subprocess
    for f in os.listdir(root):
        if not f.endswith('.dart'): continue
        s=open(root+f).read()
        m=re.search(r'\bclass '+cls+r'\b[^{]*\{',s)
        if not m: continue
        body=s[m.end():]
        e=re.search(r'\n\}\n',body); body=body[:e.start()]
        c=re.search(r'(?:const |factory )?'+cls+r'\(\{(.*?)\}\)',body,re.S)
        if not c: return {}
        names=re.findall(r'(?:this\.|super\.)(\w+)',re.sub(r'//.*','',c.group(1)))
        # champs passés sans this.
        names+= [n for n in re.findall(r'(?:^|,|\})\s*(?:required )?[\w<>?, ]+?\?? (\w+)\s*(?==|,|$)',re.sub(r'//.*|@Deprecated\(.*?\)','',c.group(1),flags=re.S)) if n not in names]
        ty={}
        for n in names:
            t=re.search(r'final ([^;=\n]+?) '+n+r';',body) or re.search(r'^  ([\w<>?, ]+) get '+n+r'\b',body,re.M)
            ty[n]=t.group(1) if t else '??'
        return {k.lstrip('_'):(v if v!='??' or not k.startswith('_') else 'Color?') for k,v in ty.items()}
C='InputDecorationThemeData InputDecoration ButtonStyle DialogThemeData TextSelectionThemeData IconButtonThemeData ElevatedButtonThemeData FilledButtonThemeData TextButtonThemeData OutlinedButtonThemeData MenuThemeData MenuButtonThemeData MenuStyle MenuBarThemeData PopupMenuThemeData DropdownMenuThemeData TooltipThemeData DividerThemeData CheckboxThemeData RadioThemeData SwitchThemeData ListTileThemeData BottomSheetThemeData CardThemeData AppBarThemeData ChipThemeData ProgressIndicatorThemeData ScrollbarThemeData SliderThemeData SnackBarThemeData FloatingActionButtonThemeData TabBarThemeData ExpansionTileThemeData BottomNavigationBarThemeData NavigationBarThemeData NavigationRailThemeData DataTableThemeData DatePickerThemeData TimePickerThemeData SearchBarThemeData DrawerThemeData BadgeThemeData SegmentedButtonThemeData'.split()
if __name__=='__main__':
    import collections
    kinds=collections.Counter()
    for c in C:
        a=ctor(F,c); b=ctor(M,c)
        print(c,len(a),len(b),'nouveaux:',sorted(set(b)-set(a)),'retirés:',sorted(set(a)-set(b)),'inconnus',[k for k,v in a.items() if v=='??'])
        kinds.update(a[k] for k in a)
    print(kinds)
