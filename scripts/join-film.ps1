# Puts film.avi and film.wav together with the editor that is part of Windows. powershell -File scripts/join-film.ps1 <folder>
param([string]$Folder)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Runtime.WindowsRuntime
foreach ($t in "Windows.Media.Editing.MediaComposition,Windows.Media.Editing", "Windows.Media.Editing.MediaClip,Windows.Media.Editing", "Windows.Media.Editing.BackgroundAudioTrack,Windows.Media.Editing", "Windows.Storage.StorageFile,Windows.Storage", "Windows.Storage.StorageFolder,Windows.Storage", "Windows.Media.MediaProperties.MediaEncodingProfile,Windows.Media.MediaProperties", "Windows.Media.Transcoding.TranscodeFailureReason,Windows.Media") { [void][Type]::GetType("$t,ContentType=WindowsRuntime", $true) }
$ways = [System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq "AsTask" -and $_.GetParameters().Count -eq 1 }
function Wait-For($Op, [Type]$Kind) {
    $way = $ways | Where-Object { $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' } | Select-Object -First 1
    $way.MakeGenericMethod($Kind).Invoke($null, @($Op)).GetAwaiter().GetResult()
}
function Wait-Render($Op) {
    $way = $ways | Where-Object { $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperationWithProgress`2' } | Select-Object -First 1
    $way.MakeGenericMethod([Windows.Media.Transcoding.TranscodeFailureReason], [double]).Invoke($null, @($Op)).GetAwaiter().GetResult()
}
# a WinRT list has no Add that PowerShell can see
function Add-To($List, [Type]$Kind, $Thing) {
    [void][System.Collections.Generic.ICollection`1].MakeGenericType($Kind).GetMethod("Add").Invoke($List, @($Thing))
}
$Folder = (Resolve-Path $Folder).Path
$video = Wait-For ([Windows.Storage.StorageFile]::GetFileFromPathAsync("$Folder\film.avi")) ([Windows.Storage.StorageFile])
$sound = Wait-For ([Windows.Storage.StorageFile]::GetFileFromPathAsync("$Folder\film.wav")) ([Windows.Storage.StorageFile])
$place = Wait-For ([Windows.Storage.StorageFolder]::GetFolderFromPathAsync($Folder)) ([Windows.Storage.StorageFolder])
$film = New-Object Windows.Media.Editing.MediaComposition
Add-To $film.Clips ([Windows.Media.Editing.MediaClip]) (Wait-For ([Windows.Media.Editing.MediaClip]::CreateFromFileAsync($video)) ([Windows.Media.Editing.MediaClip]))
Add-To $film.BackgroundAudioTracks ([Windows.Media.Editing.BackgroundAudioTrack]) (Wait-For ([Windows.Media.Editing.BackgroundAudioTrack]::CreateFromFileAsync($sound)) ([Windows.Media.Editing.BackgroundAudioTrack]))
$as = [Windows.Media.MediaProperties.MediaEncodingProfile]::CreateMp4([Windows.Media.MediaProperties.VideoEncodingQuality]::HD1080p)
$as.Video.Width = 2560; $as.Video.Height = 1440; $as.Video.Bitrate = 8000000
$as.Video.FrameRate.Numerator = 60; $as.Video.FrameRate.Denominator = 1
$out = Wait-For ($place.CreateFileAsync("recommendation-society.mp4", [Windows.Storage.CreationCollisionOption]::ReplaceExisting)) ([Windows.Storage.StorageFile])
"{0}" -f (Wait-Render ($film.RenderToFileAsync($out, [Windows.Media.Editing.MediaTrimmingPreference]::Precise, $as)))
