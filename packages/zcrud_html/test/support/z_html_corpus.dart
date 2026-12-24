/// Corpus de HTML réaliste : ce que produisent Summernote (barre d'outils des
/// applications existantes), Word, Google Docs, un `contenteditable` nu et des
/// gabarits écrits en code.
library;

const Map<String, String> kZHtmlCorpus = <String, String>{
  'paragraphe': '<p>Bonjour <b>gras</b>, <i>italique</i>, <u>souligné</u>, '
      '<s>barré</s>.</p>',
  'strong et em': '<p><strong>Important</strong> et <em>nuancé</em></p>',
  'imbrication': '<p>a<b>b<i>c<u>d</u></i></b><i>e</i></p>',
  'texte nu avec br': 'Division de la Lutte<br>contre la Fraude<br><br>'
      '<b>Le Chef</b><br><i>(1) Qualité</i>',
  'contenteditable': 'Première ligne<div>Deuxième ligne</div>'
      '<div><br></div><div>Quatrième</div>',
  'br dans paragraphe': '<p>un<br>deux<br><b>trois</b></p>',
  'paragraphe vide': '<p>avant</p><p><br></p><p></p><p>après</p>',
  'espaces insécables': '<p>a&nbsp;&nbsp;b &amp; c &lt;d&gt;</p>',
  'titres': '<h1>Un</h1><h2 style="text-align: center;">Deux</h2>'
      '<h3>Trois</h3><h6>Six</h6>',
  'couleurs': '<p><span style="color: rgb(255, 0, 0);">rouge</span> '
      '<font color="#0000ff">bleu</font> '
      '<span style="background-color: rgba(255, 255, 0, 0.5);">surligné</span>'
      ' <span style="color:darkgreen">vert</span></p>',
  'font summernote': '<p><font color="#ff0000" '
      'style="background-color: rgb(255, 255, 0);">les deux</font></p>',
  'tailles': '<p><span style="font-size: 18px;">18 px</span>'
      '<span style="font-size: 12pt;">12 pt</span>'
      '<font size="5">cinq</font></p>',
  'polices': '<p><span style="font-family: &quot;Comic Sans MS&quot;;">'
      'Comic</span> <span style="font-family: Arial, sans-serif">Arial</span>'
      '</p>',
  'alignements': '<p style="text-align: center;">centre</p>'
      '<p style="text-align: right;">droite</p>'
      '<p style="text-align: justify;">justifié</p>'
      '<p align="center">ancien</p>'
      '<div style="text-align:center"><b>bloc</b></div>',
  'retrait': '<p style="margin-left: 25px;">un</p>'
      '<p style="margin-left: 50px;">deux</p>'
      '<p style="margin-left: 1.5em;">autre</p>',
  'interligne': '<p style="line-height: 1.8;">espacé</p>',
  'droite à gauche': '<p dir="rtl" style="text-align: right;">مرحبا <b>بك</b>'
      '</p>',
  'listes': '<ul><li>un</li><li><b>deux</b> suite</li></ul>'
      '<ol><li>a</li><li>b</li></ol>',
  'liste imbriquée': '<ul><li>un<ul><li>un.un</li><li>un.deux<ol><li>x</li>'
      '</ol></li></ul></li><li>deux</li></ul>',
  'liste imbriquée summernote': '<ul><li>un</li><ul><li>un.un</li></ul>'
      '<li>deux</li></ul>',
  'liste à paragraphes': '<ul><li><p>un</p></li><li><p class="x">deux</p></li>'
      '</ul>',
  'liste riche': '<ul><li><p>un</p><p>bis</p></li><li>a<br>b</li></ul>',
  'liste numérotée depuis 5': '<ol start="5" type="a"><li>e</li>'
      '<li value="9">i</li></ol>',
  'item vide': '<ul><li><br></li><li>x</li></ul>',
  'lien': '<p>Voir <a href="https://example.com/?a=1&amp;b=2" target="_blank" '
      'title="Aide">le <b>site</b></a>.</p>',
  'ancre': '<p><a name="haut"></a>Texte <a id="b">nommé</a></p>',
  'indices': '<p>H<sub>2</sub>O et m<sup>2</sup></p>',
  'code': '<p>Lancer <code>dart test</code></p><pre>ligne 1\n  ligne 2</pre>',
  'pre coloré': '<pre class="dart"><span class="k">final</span> x;</pre>',
  'citation': '<blockquote>Une phrase.</blockquote>'
      '<blockquote class="blockquote"><p>Un</p><p>Deux</p></blockquote>',
  'filet': '<p>avant</p><hr><p>après</p>',
  'tableau summernote': '<p>Situation :</p><table class="table '
      'table-bordered"><tbody><tr><td>Marchandise</td><td>Valeur</td></tr>'
      '<tr><td><b>Riz</b></td><td style="text-align: right;">12 000</td></tr>'
      '</tbody></table><p><br></p>',
  'tableau fusionné': '<table border="1"><thead><tr><th colspan="2">Titre</th>'
      '</tr></thead><tbody><tr><td rowspan="2">a</td><td>b</td></tr><tr>'
      '<td>c</td></tr></tbody></table>',
  'image': '<p>Avant <img src="data:image/png;base64,iVBORw0KGgo=" '
      'style="width: 50%;" alt="sceau"> après</p>',
  'figure': '<figure><img src="https://example.com/a.png">'
      '<figcaption>Vue</figcaption></figure>',
  'vidéo': '<p><iframe src="//www.youtube.com/embed/x" width="640" '
      'height="360" frameborder="0"></iframe><br></p>',
  'classes et identifiants': '<p id="p1" class="lead">Un <span class="tag">a'
      '</span><span class="tag">b</span> <mark>m</mark> '
      '<abbr title="Direction">DLCFTI</abbr></p>',
  'icône de police': '<p><i class="fa fa-check"></i> Conforme</p>',
  'word': '<p class="MsoNormal" style="margin-bottom:0cm;text-align:justify">'
      '<span lang="FR" style="font-size:12.0pt;font-family:&quot;Times New '
      'Roman&quot;,serif">Procès-verbal<o:p></o:p></span></p>'
      '<!--EndFragment-->',
  'google docs': '<b style="font-weight:normal;" id="docs-internal-guid-1">'
      '<p dir="ltr" style="line-height:1.38;"><span style="font-size:11pt;'
      'color:#000000;white-space:pre-wrap;">Deux  espaces</span></p>'
      '<ul><li dir="ltr"><p dir="ltr"><span>item</span></p></li></ul></b>',
  'conteneurs': '<div class="page"><section><h2>Titre</h2>texte nu'
      '<p>paragraphe</p></section><footer>fin</footer></div>',
  'mise en page html': '<p>un</p>\n\n  <p>deux\n    suite</p>\n'
      '<ul>\n  <li>a</li>\n  <li>b</li>\n</ul>\n',
  'détails et définitions': '<details><summary>Plus</summary>corps</details>'
      '<dl><dt>T</dt><dd>D</dd></dl>',
  'formulaire': '<p><input type="checkbox" checked=""> Vérifié</p>',
  'svg': '<p><svg viewBox="0 0 1 1"><path d="M0 0"></path></svg></p>',
  'latex': r'<p>Formule $$\frac{a}{b} < c$$ et \(x\)</p>',
  'couleur dynamique': '<p style="color: var(--x)"><span style="color:'
      'inherit">hérité</span></p>',
  'relatif dans absolu': '<p><span style="font-size: 18px"><span '
      'style="font-size: 1.2em">grand</span></span></p>',
  'mal fermé': '<p>un <b>gras<p>deux</p>',
  'document complet': '<html><head><title>T</title></head><body dir="rtl">'
      '<p>corps</p></body></html>',
  'cellule orpheline': '<tr><td>perdue</td></tr>',
};
