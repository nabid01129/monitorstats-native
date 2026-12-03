param([string]$BuildDirectory)
$ErrorActionPreference='Stop'
$a=[Reflection.Assembly]::LoadFrom((Join-Path ([IO.Path]::GetFullPath($BuildDirectory)) 'MonitorStats Native.exe'))
$t=$a.GetType('FanControlReader');$flags=[Reflection.BindingFlags]'Static,NonPublic'
Add-Type 'public class FanOld { public bool HasValue {get;set;} public double Value {get;set;} } public class FanNew { public FanOld Value {get;set;} }'
$read=$t.GetMethod('ReadSensorValue',$flags)
foreach($n in @(0,725,-1,[double]::NaN,[double]::PositiveInfinity)){
 foreach($nested in @($false,$true)){
  $value=(New-Object FanOld -Property @{HasValue=$true;Value=[double]$n})
  if($nested){$value=(New-Object FanNew -Property @{Value=$value})}
  $result=$read.Invoke($null,@($value.PSObject.BaseObject))
  if($n -ge 0 -and ![double]::IsInfinity($n)){if($result -ne $n){throw 'Valid fan reading lost'}}elseif($null -ne $result){throw 'Invalid fan reading accepted'}
 }
}
foreach($s in @((New-Object FanOld -Property @{HasValue=$false;Value=[double]0}),(New-Object FanNew),(New-Object FanNew -Property @{Value=(New-Object FanOld)}))){
 if($null -ne $read.Invoke($null,@($s.PSObject.BaseObject))){throw 'Unavailable sensor accepted'}
}
$d=New-Object 'System.Collections.Generic.Dictionary[string,string]';$d.Add('f','CPU Fan')
$decode=$t.GetMethod('DecodeFanReply',$flags)
foreach($n in @(0,725)){
 foreach($wrapped in @($false,$true)){
  [byte[]]$v=[BitConverter]::GetBytes([float]$n)
  [byte[]]$body=if($wrapped){@(10,1,102,16,2,42,5,13)+$v}else{@(10,1,102,16,2,45)+$v}
  [byte[]]$wire=@(10,$body.Length)+$body
  $json=$decode.Invoke($null,@($wire,$d.PSObject.BaseObject))|ConvertFrom-Json
  if($json.fans.Count -ne 1 -or $json.fans[0].value -ne $n){throw 'Wire format failed'}
 }
}
foreach($wire in @([byte[]]@(10,7,10,1,102,16,2,42,0),[byte[]]@(10,5,10,1,102,16,2))){
 if(($decode.Invoke($null,@($wire,$d.PSObject.BaseObject))|ConvertFrom-Json).fans.Count -ne 0){throw 'Missing value accepted'}
}
Write-Output 'Old/new fan formats, zero RPM, unavailable and invalid readings passed'
