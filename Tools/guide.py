from reportlab.pdfgen.canvas import Canvas
from reportlab.lib.colors import HexColor
from math import sin, cos, pi
c=Canvas('Tert/Resources/First Pages.pdf',pagesize=(540,720))
c.setTitle("First Pages")
c.setAuthor("Tert")
def line(x,y,r,b,weight=.5):
 c.setLineWidth(weight)
 c.line(x,y,r,b)
def text(x,y,s,font="Helvetica",size=12):
 c.setFont(font,size)
 c.drawString(x,y,s)
def head(i,title):
 c.setFillGray(.09)
 c.setStrokeGray(.1)
 text(44,666,"T E R T     /     R E A D E R",size=9)
 text(437,666,"0"+str(i)+"   /   04",size=10)
 line(44,651,496,651)
 text(42,560,title,"Times-Roman",57)
def art(idx):
 c.saveState()
 c.translate(270,364)
 if idx==0:
  for i in range(50):
   a=(i-25)*.022
   c.saveState()
   c.rotate(a*52)
   c.setLineWidth(.9)
   c.bezier(-138,0,-68,112+i*1.25,61,-178+i*1.85,138,0)
   c.bezier(-138,0,-68,-89-i*1.85,61,170-i*1.25,138,0)
   c.restoreState()
 elif idx==1:
  for i in range(32):
   for j in [-1,1]:
    c.setLineWidth(1)
    c.bezier(j*8,-83,j*(100+i*2),-25,j*(22+i*3),80,j*(135+i*1.3),100-i*5)
 elif idx==2:
  for i in range(32):
   c.saveState()
   c.scale(1.46,1)
   c.rotate(i*2.7)
   c.setLineWidth(.8)
   c.rect(-80,-80,160,160)
   c.restoreState()
 else:
  for i in range(40):
   c.setLineWidth(1)
   c.ellipse(-150+i*3.1,-110+i*.9,150-i*.9,110-i*3.1)
 c.restoreState()
pages=[
 ("First pages",["Start with one document. Keep another page in sight when","you need it. Try the split button in the top bar now."],["Open files   /   Command O","Show thumbnails   /   Command Option 1"]),
 ("Side by side",["Each pane has its own place, zoom and layout. Click inside","a pane to control it. Drag the divider to adjust the balance."],["Split or merge   /   Command D","Open a different file beside this one   /   Command Shift O"]),
 ("In your rhythm",["Use the layout menu to scroll down, glide sideways or turn","two pages at a time. Click the percentage to fit the page."],["Find text   /   Command F","Jump to a page   /   Command L"]),
 ("Just the page",["Hide the controls and settle in. Press Escape to bring them","back. Full screen works independently of focus mode."],["Focus   /   Command Shift F","Full screen   /   Control Command F"])]
for i,(title,copy,keys) in enumerate(pages):
 head(i+1,title)
 art(i)
 for j,s in enumerate(copy):text(44,182-24*j,s,"Times-Roman",18)
 line(44,117,496,117)
 for j,s in enumerate(keys):text(44,88-20*j,s,size=11)
 c.showPage()
c.save()
