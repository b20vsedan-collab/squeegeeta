// Stands in for the launcher (vodka.exe): loads mods\opensix_lite.dll beside it and reads the game's archives through it, as the launcher does:
// ReadFile on an ordinary handle with the place in the OVERLAPPED. (Reads on an overlapped handle go past the loader.) Lines in: archive place size sha1.
using System;using System.IO;using System.Runtime.InteropServices;using System.Security.Cryptography;using System.Threading;
static class P{
 [DllImport("kernel32",CharSet=CharSet.Unicode,SetLastError=true)]static extern IntPtr LoadLibraryW(string n);
 [DllImport("kernel32",CharSet=CharSet.Unicode,SetLastError=true)]static extern IntPtr CreateFileW(string n,uint a,uint s,IntPtr p,uint d,uint f,IntPtr t);
 [DllImport("kernel32",SetLastError=true)]static extern bool ReadFile(IntPtr h,IntPtr b,int n,out int r,IntPtr o);
 static int Main(string[] a){
  string g=Environment.GetEnvironmentVariable("LARP_GAME_DIR"),here=AppDomain.CurrentDomain.BaseDirectory,up=Path.GetDirectoryName(here.TrimEnd('\\'));
  if(LoadLibraryW(here+"mods\\opensix_lite.dll")==IntPtr.Zero){Console.WriteLine("the loader did not load: "+Marshal.GetLastWin32Error());return 2;}
  bool on=false;for(int i=0;i<900&&!on;i++){Thread.Sleep(100);foreach(var f in Directory.GetFiles(up,"opensix-mods.log",SearchOption.AllDirectories))try{using(var s=new StreamReader(new FileStream(f,FileMode.Open,FileAccess.Read,FileShare.ReadWrite|FileShare.Delete))){var t=s.ReadToEnd();if(t.Contains("Lite: packs active"))on=true;if(t.Contains("leaving stock data")){Console.WriteLine("the loader refused the files: "+t.Substring(t.IndexOf("Lite:")));return 3;}}}catch(IOException){}}
  if(!on){Console.WriteLine("the loader never said active");return 4;}
  IntPtr ov=Marshal.AllocHGlobal(32);var H=new System.Collections.Generic.Dictionary<string,IntPtr>();foreach(var n in new[]{"levels","packs"})H[n]=CreateFileW(g+"\\"+n+".rpf",0x80000000,7,IntPtr.Zero,3,0,IntPtr.Zero);
  int ok=0,bad=0,err=0;foreach(var l in File.ReadAllLines(a[0])){var w=l.Split(' ');int z=int.Parse(w[2]),n;IntPtr b=Marshal.AllocHGlobal(z);for(int i=0;i<32;i++)Marshal.WriteByte(ov,i,0);Marshal.WriteInt64(ov,16,long.Parse(w[1]));
   if(!ReadFile(H[w[0]],b,z,out n,ov)){bad++;err=Marshal.GetLastWin32Error();}else{var d=new byte[n];Marshal.Copy(b,d,0,n);if(n==z&&BitConverter.ToString(SHA1.Create().ComputeHash(d)).Replace("-","")==w[3])ok++;else bad++;}Marshal.FreeHGlobal(b);}
  Console.WriteLine("right "+ok+" wrong "+bad+(err!=0?" last error 0x"+(0x80070000L+err).ToString("X"):""));return bad==0&&ok>0?0:1;}}
