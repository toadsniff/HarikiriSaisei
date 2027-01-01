using System;
using System.IO;
using System.Drawing;
using System.Diagnostics;
using System.Windows.Forms;
using System.Reflection;
[assembly:AssemblyTitle("Harikiri Saisei Offline Installer")]
[assembly:AssemblyProduct("Harikiri Saisei")]
[assembly:AssemblyVersion("1.0.0.2")]
[assembly:AssemblyInformationalVersion("1.0.0-rc2")]
class Setup:Form{
 readonly Color ink=Color.FromArgb(13,27,42), paper=Color.FromArgb(247,243,231), mint=Color.FromArgb(115,225,179),green=Color.FromArgb(39,102,78),muted=Color.FromArgb(182,200,221);
 Label[] row=new Label[Game.All.Length]; Label status,source;
 Button select,choose,action,settings; TextBox dest; CheckBox autoName;
 Game game; string rom,baseFolder;bool editing,done;
 Label TextLine(string msg,int x,int y,int w,int h,float pt,Color col,bool bold){
  Label l=new Label{Text=msg,ForeColor=col,Font=new Font("Segoe UI",pt,bold?FontStyle.Bold:FontStyle.Regular),TextAlign=ContentAlignment.MiddleLeft,AutoEllipsis=true,UseMnemonic=false};
  l.SetBounds(x,y,w,h);Controls.Add(l);return l;
 }
 Button Btn(string msg,int x,int y,int w,Color back,Color fore,EventHandler click){
  Button b=new Button{Text=msg,BackColor=back,ForeColor=fore,FlatStyle=FlatStyle.Flat,Font=new Font("Segoe UI",10,FontStyle.Bold),Cursor=Cursors.Hand};
  b.FlatAppearance.BorderSize=0;b.SetBounds(x,y,w,40);b.Click+=click;Controls.Add(b);return b;
 }
 void PathText(string s){editing=true;dest.Text=s;editing=false;}
 void Highlight(){
  for(int i=0;i<row.Length;i++){
   bool match=Game.All[i]==game;
   row[i].Text=(match?"  ✓   ":"       ")+Game.All[i].Title;
   row[i].BackColor=match?green:Color.FromArgb(20,38,57);row[i].ForeColor=match?paper:muted;
  }
 }
 void ShowProblem(Exception ex){MessageBox.Show(this,ex.Message,"Harikiri Saisei",MessageBoxButtons.OK,MessageBoxIcon.Warning);}
 void Pick(object sender,EventArgs args){
  using(var dlg=new OpenFileDialog{Filter="NES cartridge (*.nes)|*.nes",Title="Select your original NES cartridge file",RestoreDirectory=true}){
   if(dlg.ShowDialog(this)!=DialogResult.OK)return;
   try{
    Game next=Game.Identify(dlg.FileName);
    if(done)autoName.Checked=true;
    if(game==null || autoName.Checked)PathText(Engine.Suggest(baseFolder,next));
    game=next;rom=dlg.FileName;done=false;source.Text=Path.GetFileName(rom)+"   /   SHA-256 verified";
    status.Text="Setup copies your ROM into this folder. Keep the installed copy private.";
    select.Text="Change ROM";action.Text="Install game";
    action.Enabled=choose.Enabled=autoName.Enabled=dest.Enabled=true;
    settings.Visible=false;Highlight();
   }catch(Exception ex){ShowProblem(ex);}
  }
 }
 void Browse(object sender,EventArgs args){
  using(var d=new FolderBrowserDialog{Description="Choose a parent folder. Setup creates the game folder inside it.",SelectedPath=baseFolder}){
   if(d.ShowDialog(this)!=DialogResult.OK)return;
   string proposed=Engine.Suggest(d.SelectedPath,game);
   baseFolder=Path.GetDirectoryName(proposed);autoName.Checked=true;PathText(proposed);
  }
 }
 void Run(string name){
  try{Process.Start(new ProcessStartInfo(Path.Combine(dest.Text,name)){WorkingDirectory=dest.Text,UseShellExecute=false}).Dispose();Close();}catch(Exception ex){ShowProblem(ex);}
 }
 void Go(object sender,EventArgs args){
  if(done){Run(game.Launcher);return;}
  try{
   UseWaitCursor=true;status.Text="Checking your cartridge and installing locally...";status.Refresh();
   Engine.Install(game,rom,dest.Text);PathText(Path.GetFullPath(dest.Text.Trim()));
   done=true;choose.Enabled=dest.Enabled=autoName.Enabled=false;
   status.Text="Installed. Start the game or choose your display mode.";select.Text="Install another";
   settings.Visible=true;action.Text="Start game";
  }catch(Exception ex){status.Text="Installation stopped. Check the selected file and destination.";ShowProblem(ex);}
  finally{UseWaitCursor=false;}
 }
 Setup(){
  Text="Harikiri Saisei  |  Offline installer   1.0 RC2";
  Font=new Font("Segoe UI",10);BackColor=ink;ForeColor=paper;
  AutoScaleMode=AutoScaleMode.Dpi;AutoScaleDimensions=new SizeF(96,96);
  ClientSize=new Size(740,605);FormBorderStyle=FormBorderStyle.FixedDialog;MaximizeBox=false;StartPosition=FormStartPosition.CenterScreen;
  TextLine("HARIKIRI SAISEI   ハリキリ再生",28,14,687,50,23,paper,true);
  TextLine("JAPANESE FAMICOM BASEBALL   /   WINDOWS x64",30,64,675,23,10,mint,true);
  TextLine("Select a ROM to identify your game",30,100,675,31,14,paper,true);
  for(int i=0;i<row.Length;i++)row[i]=TextLine("",30,141+i*35,680,32,10,paper,true);
  Highlight();
  select=Btn("Select your ROM",30,330,175,green,paper,Pick);
  source=TextLine("Use your own unmodified .nes file.",220,330,490,40,10,muted,false);
  TextLine("INSTALL DESTINATION",30,386,260,25,10,paper,true);
  autoName=new CheckBox{Text="Create suggested game folder",Checked=true,Enabled=false};autoName.SetBounds(436,384,276,28);Controls.Add(autoName);
  dest=new TextBox{BackColor=ink,ForeColor=paper,Enabled=false,Font=new Font("Segoe UI",11)};dest.SetBounds(30,425,544,34);Controls.Add(dest);
  baseFolder=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile),"Games");
  dest.TextChanged+=delegate{if(!editing)autoName.Checked=false;};
  autoName.CheckedChanged+=delegate{if(game!=null && !done && autoName.Checked)try{string proposed=Engine.Suggest(dest.Text,game);baseFolder=Path.GetDirectoryName(proposed);PathText(proposed);}catch(Exception ex){autoName.Checked=false;ShowProblem(ex);}};
  choose=Btn("Choose...",584,418,126,green,paper,Browse);choose.Enabled=false;
  status=TextLine("Works offline. No downloads or developer tools required.",30,469,680,54,10,muted,false);
  action=Btn("Install game",30,534,175,paper,ink,Go);action.Enabled=false;
  settings=Btn("Display settings",219,534,173,green,paper,delegate{Run("DisplaySettings.exe");});settings.Visible=false;
  Btn("Licenses",461,534,128,Color.FromArgb(33,56,79),paper,delegate{
   using(var form=new Form{Text="Component licenses",StartPosition=FormStartPosition.CenterParent,ClientSize=new Size(690,480)})
   using(var payload=Assembly.GetExecutingAssembly().GetManifestResourceStream("Payload"))
   using(var zip=new System.IO.Compression.ZipArchive(payload,System.IO.Compression.ZipArchiveMode.Read))
   using(var reader=new StreamReader(zip.GetEntry("common/Notices.txt").Open())){
    form.Controls.Add(new TextBox{Multiline=true,ReadOnly=true,ScrollBars=ScrollBars.Vertical,Dock=DockStyle.Fill,Font=new Font("Segoe UI",10),Text=reader.ReadToEnd()});
    form.ShowDialog(this);
   }
  });
  Btn("Close",600,534,110,Color.FromArgb(33,56,79),paper,delegate{Close();});
 }
 [STAThread] static void Main(){Application.EnableVisualStyles();Application.SetCompatibleTextRenderingDefault(false);Application.Run(new Setup());}
}
