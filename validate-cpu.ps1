param([string]$BuildDirectory)
$ErrorActionPreference='Stop'
$exe=Join-Path ([IO.Path]::GetFullPath($BuildDirectory)) 'MonitorStats Native.exe'
$source=@"
using System;using System.Linq;
public static class CpuChecks {
 static ProcessCpuSample P(int id,ulong born,string name,ulong ticks){return new ProcessCpuSample{Id=id,Created=born,Name=name,Ticks=ticks};}
 public static void Run(){
  var t=new ProcessCpuTracker();
  if(t.Sample(new[]{P(1,1,"app",900000000),P(2,2,"APP",0)},1000,1000,4).Length!=0)throw new Exception("Lifetime CPU counted");
  var r=t.Sample(new[]{P(1,1,"app",920000000),P(2,2,"APP",10000000)},6000,1000,4);
  if(r.Length!=1||Math.Abs(r[0].Percent-15)>0.001)throw new Exception("CPU normalization or grouping failed");
  r=t.Sample(new[]{P(1,99,"new",99999999999),P(2,2,"APP",0)},11000,1000,4);
  if(r.Length!=0)throw new Exception("PID reuse or reset manufactured CPU");
  r=t.Sample(new ProcessCpuSample[0],16000,1000,4);
  if(r.Length!=0)throw new Exception("Exited process retained");
  var many=Enumerable.Range(1,8).Select(i=>P(i,1,"app"+i,(ulong)i*1000000)).ToArray();

  // Distinct snapshots ensure a retained baseline is not mutated.
  t=new ProcessCpuTracker();t.Sample(Enumerable.Range(1,8).Select(i=>P(i,1,"app"+i,0)),21000,1000,4);
  r=t.Sample(many,26000,1000,4);if(r.Length!=5||r[0].Name!="app8")throw new Exception("CPU top-five ranking failed");
 }
}
"@
[void][Reflection.Assembly]::LoadFrom($exe)
$folder=Split-Path $exe
$file=Join-Path $folder 'CpuChecks.cs'
[IO.File]::WriteAllText($file,$source)
$framework=Join-Path $env:WINDIR 'Microsoft.NET/Framework64/v4.0.30319'
& (Join-Path $framework 'csc.exe') /nologo /target:library /platform:anycpu /optimize+ ("/r:"+$exe) ("/out:"+(Join-Path $folder 'CpuChecks.dll')) $file
if($LASTEXITCODE -ne 0){throw 'CPU validation compilation failed'}
$a=[Reflection.Assembly]::LoadFrom((Join-Path $folder 'CpuChecks.dll'))
$a.GetType('CpuChecks').GetMethod('Run').Invoke($null,@())
'CPU interval, processor normalization, grouping, PID reuse, counter reset, exit and top-five checks passed'
