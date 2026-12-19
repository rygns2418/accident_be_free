# Regenerate the original Korean navigation prompts offline on Windows.
# Run in PowerShell 7. No input recordings are needed.
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Speech
$folder = Join-Path $PSScriptRoot '..\audio\byeongjeom'
[void][IO.Directory]::CreateDirectory($folder)
$lines = [ordered]@{
    left = "정문에서 좌회전하세요."
    school = "어린이 보호 구역입니다. 서행하세요."
    right = "잠시 후, 우회전하세요."
    right300 = "삼백 미터 앞, 금곡초교 사거리에서 우회전하세요."
    camera50 = "삼백 미터 앞, 시속 오십 킬로미터 단속 구간입니다."
    middle = "가운데 차로로 계속 직진하세요."
    leftlane = "왼쪽 차로에서 병점역 방면으로 직진하세요."
    stay = "병점 중앙로 교차로에서 직진하세요."
    camera30 = "이백 미터 앞, 어린이 보호 구역입니다. 제한 속도는 시속 삼십 킬로미터입니다."
    near = "잠시 후, 왼쪽에 병점역 주차장 입구가 있습니다."
    left300 = "삼백 미터 앞, 병점역 주차장으로 좌회전하세요."
    work = "오른쪽 차로에 작업 차량이 있습니다."
    humansia = "휴먼시아 사거리에서 십용사로로 우회전하세요."
    surface = "오른쪽 지상 차로로 진행하세요. 지하 차도에 들어가지 않도록 주의하세요."
    bridge = "고가 아래를 지나, 파란 유도선을 따라가세요."
    station = "좌회전하세요. 횡단보도를 확인하세요."
    parking = "차단기를 지나, 표시 구역에 정차하세요."
    central = "잠시 후, 동탄 중앙로로 우회전하세요."
    merging = "오른쪽에서 합류하는 차량에 주의하세요."
}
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
