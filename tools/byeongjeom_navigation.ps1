# Regenerate the original Korean navigation prompts offline on Windows.
# Run in PowerShell 7. No input recordings are needed.
param([switch]$HomeOnly)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Speech
$folder = Join-Path $PSScriptRoot '..\audio\byeongjeom'
[void][IO.Directory]::CreateDirectory($folder)
$lines = [ordered]@{
    left = "정문에서 좌회전하세요."
    right = "잠시 후, 우회전하세요."
    right300 = "삼백 미터 앞, 금곡초교 사거리에서 우회전하세요."
    near = "잠시 후, 병점역 주차장으로 좌회전하세요."
    left300 = "삼백 미터 앞, 병점역 주차장으로 좌회전하세요."
    humansia = "휴먼시아 사거리에서 십용사로로 우회전하세요."
    surface = "잠시 후, 오른쪽 지상 차로로 진행하세요."
    bridge = "고가 아래로 진입한 뒤, 오른쪽 길로 진행하세요."
    central = "잠시 후, 동탄 중앙로로 우회전하세요."
}
$homeLines = [ordered]@{
    under = "잠시 후, 고가 아래로 직진하세요."
    park300 = "삼백 미터 앞, 마당뫼 사거리에서 좌회전하세요."
    parkroad = "잠시 후, 동탄 공원로로 좌회전하세요."
    bank300 = "삼백 미터 앞, 은행 사거리에서 우회전하세요."
    bank = "잠시 후, 동탄 지성로로 우회전하세요."
    hak300 = "삼백 미터 앞, 학동초 사거리에서 우회전하세요."
    hak = "잠시 후, 학동초 사거리에서 우회전하세요."
    homegate = "잠시 후, 금호 어울림 정문으로 좌회전하세요."
}
if ($HomeOnly) { $lines.Clear() }
foreach ($name in $homeLines.Keys) { $lines[$name] = $homeLines[$name] }
$format = [System.Speech.AudioFormat.SpeechAudioFormatInfo]::new(16000, 'Sixteen', 'Mono')
$voice = [System.Speech.Synthesis.SpeechSynthesizer]::new()
try {
    $voice.SelectVoice("Microsoft Heami Desktop")
    $voice.Rate = 1
    foreach ($key in $lines.Keys) {
        $voice.SetOutputToWaveFile((Join-Path $folder "$key.wav"), $format)
        $voice.Speak($lines[$key])
        $voice.SetOutputToNull()
    }
} finally {
    $voice.Dispose()
}
