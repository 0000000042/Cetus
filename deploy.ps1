# Cetus（AI识别框工具）一键部署 · Windows 10/11 64 位
# 不需要 Python，不需要管理员权限。装到 %USERPROFILE%\DFY\Cetus，并在桌面和开始菜单建快捷方式。
# 再运行一次 = 更新/修复（已下载的文件会跳过，断了的下载会续传）。
$ErrorActionPreference = 'Stop'
if (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'tools\run_source.ps1')) {
  & (Join-Path $PSScriptRoot 'tools\run_source.ps1') @args
  exit $LASTEXITCODE
}
$ProgressPreference = 'SilentlyContinue'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}
$Owner = '0000000042'; $Repo = 'Cetus'; $Tag = 'v1.1.0'
$ArchiveSHA256 = '2e48c88555b5ecfcbc36c662ec74f8bbef239a5be08b25a7be3a2bff7d84d5fa'
$Name  = 'Cetus AI识别框工具'
$Dest  = if ($env:CETUS_INSTALL_ROOT) { $env:CETUS_INSTALL_ROOT } else { Join-Path $env:USERPROFILE 'DFY\Cetus' }
$Base  = "https://github.com/$Owner/$Repo/releases/download/$Tag"
$NeedGB = 1

function Say($m, $c = 'Cyan') { Write-Host $m -ForegroundColor $c }
function Get-ArchiveHash([string]$Path) {
  $hash = [Security.Cryptography.SHA256]::Create()
  $stream = [IO.File]::OpenRead($Path)
  try { return [BitConverter]::ToString($hash.ComputeHash($stream)).Replace('-', '') }
  finally { $stream.Dispose(); $hash.Dispose() }
}
function Fetch([string]$Url, [string]$Out) {
  if ((Test-Path -LiteralPath $Out) -and (Get-ArchiveHash $Out) -eq $ArchiveSHA256) {
    Say "  已校验 $(Split-Path $Out -Leaf)" 'DarkGray'
    return
  }
  $dir = Split-Path $Out
  if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  $part = "$Out.part"
  Say "  下载 $(Split-Path $Out -Leaf)"
  $curl = Join-Path $env:WINDIR 'System32\curl.exe'
  $ok = $false
  if (Test-Path $curl) {
    & $curl -L --fail --retry 5 --retry-delay 3 -C - -# -o $part $Url
    $ok = ($LASTEXITCODE -eq 0)
  }
  if (-not $ok) { Invoke-WebRequest -Uri $Url -OutFile $part -UseBasicParsing }
  if ((Get-ArchiveHash $part) -ne $ArchiveSHA256) {
    Remove-Item -LiteralPath $part
    throw '下载包校验失败，请重试。 / Download checksum mismatch. Please retry.'
  }
  Move-Item -Force -LiteralPath $part -Destination $Out
}
function Unzip([string]$Zip, [string]$To) {
  Say "  解压 $(Split-Path $Zip -Leaf)"
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $z = [IO.Compression.ZipFile]::OpenRead($Zip)
  try {
    # Install the version-specific runtime before replacing the launcher.
    foreach ($e in ($z.Entries | Sort-Object { [int]($_.FullName -eq 'Cetus.exe') })) {
      $p = Join-Path $To $e.FullName
      if ($e.FullName -eq 'label_map.json' -and (Test-Path -LiteralPath $p)) { continue }
      if ($e.FullName.EndsWith('/')) { New-Item -ItemType Directory -Force -Path $p | Out-Null; continue }
      $d = Split-Path $p; if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
      [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $p, $true)
    }
  } finally { $z.Dispose() }
}
# 用 Unicode 版 IShellLinkW 建快捷方式：WScript.Shell 走系统 ANSI 代码页，非中文 Windows 上存不了中文名
Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices; using System.Text;
[ComImport, Guid("00021401-0000-0000-C000-000000000046")] class DfyCShellLink { }
[ComImport, InterfaceType(ComInterfaceType.InterfaceIsIUnknown), Guid("000214F9-0000-0000-C000-000000000046")]
interface IDfyShellLinkW {
  void GetPath([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder f, int c, IntPtr d, uint fl);
  void GetIDList(out IntPtr p); void SetIDList(IntPtr p);
  void GetDescription([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder s, int c);
  void SetDescription([MarshalAs(UnmanagedType.LPWStr)] string s);
  void GetWorkingDirectory([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder s, int c);
  void SetWorkingDirectory([MarshalAs(UnmanagedType.LPWStr)] string s);
  void GetArguments([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder s, int c);
  void SetArguments([MarshalAs(UnmanagedType.LPWStr)] string s);
  void GetHotkey(out short h); void SetHotkey(short h);
  void GetShowCmd(out int c); void SetShowCmd(int c);
  void GetIconLocation([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder s, int c, out int i);
  void SetIconLocation([MarshalAs(UnmanagedType.LPWStr)] string s, int i);
  void SetRelativePath([MarshalAs(UnmanagedType.LPWStr)] string s, uint r);
  void Resolve(IntPtr h, uint f);
  void SetPath([MarshalAs(UnmanagedType.LPWStr)] string s);
}
[ComImport, InterfaceType(ComInterfaceType.InterfaceIsIUnknown), Guid("0000010b-0000-0000-C000-000000000046")]
interface IDfyPersistFile {
  void GetClassID(out Guid g); [PreserveSig] int IsDirty();
  void Load([MarshalAs(UnmanagedType.LPWStr)] string f, uint m);
  void Save([MarshalAs(UnmanagedType.LPWStr)] string f, bool r);
  void SaveCompleted([MarshalAs(UnmanagedType.LPWStr)] string f);
  void GetCurFile([MarshalAs(UnmanagedType.LPWStr)] out string f);
}
public static class DfyLnk {
  public static void Make(string lnk, string target, string wd, string icon) {
    var l = (IDfyShellLinkW)new DfyCShellLink();
    l.SetPath(target); l.SetWorkingDirectory(wd);
    if (!String.IsNullOrEmpty(icon)) l.SetIconLocation(icon, 0);
    ((IDfyPersistFile)l).Save(lnk, true);
  }
}
"@
function Shortcut([string]$Title, [string]$Target, [string]$Icon) {
  $dirs = @([Environment]::GetFolderPath('Desktop'), (Join-Path ([Environment]::GetFolderPath('Programs')) 'DFY'))
  foreach ($d in $dirs) {
    if (-not (Test-Path -LiteralPath $d)) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
    $wd = if (Test-Path -LiteralPath $Target -PathType Container) { $Target } else { Split-Path $Target }
    [DfyLnk]::Make((Join-Path $d "$Title.lnk"), $Target, $wd, $Icon)
  }
}

try {
  Say "== $Name 一键部署 / one-click install ==" 'Green'
  Say "安装位置 / Install to: $Dest"
  New-Item -ItemType Directory -Force -Path $Dest | Out-Null
  $drive = (Get-Item -LiteralPath $Dest).PSDrive
  $free = [math]::Round((Get-PSDrive $drive.Name).Free / 1GB, 1)
  if ($free -lt $NeedGB) { throw "磁盘空间不够：需要约 $NeedGB GB，现在只剩 $free GB。" }
  $dl = Join-Path $Dest '_download'

  $archive = Join-Path $PSScriptRoot 'Cetus-win64.zip'
  if (Test-Path -LiteralPath $archive) {
    if ((Get-ArchiveHash $archive) -ne $ArchiveSHA256) { throw "本地压缩包不匹配 / Wrong ZIP for $Tag" }
  } else {
    $archive = Join-Path $dl "Cetus-$Tag-win64.zip"
    Fetch "$Base/Cetus-win64.zip" $archive
  }
  Unzip $archive $Dest
  $Launch = Join-Path $Dest 'Cetus.exe'
  if ($env:CETUS_NO_SHORTCUTS -ne '1') { Shortcut $Name $Launch $Launch }

  Say ''
  Say "完成！Done! $Name $Tag" 'Green'
  Say "程序文件在：$Dest"
  if ($env:CETUS_NO_LAUNCH -ne '1') {
    Start-Process -FilePath $Launch -WorkingDirectory (Split-Path $Launch)
  }
  exit 0
} catch {
  Say ''
  Say "部署失败 / Install failed: $($_.Exception.Message)" 'Red'
  Say '常见原因：网络断了（再双击一次会续传）、杀毒软件拦截、磁盘满了。 / Network, antivirus or disk full: just run it again, downloads resume.' 'Yellow'
  Say "还不行就截图这个窗口，到 https://github.com/$Owner/$Repo/issues 提问。" 'Yellow'
  exit 1
}
