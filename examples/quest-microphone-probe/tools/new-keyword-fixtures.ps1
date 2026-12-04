# Generate synthetic fixtures on Windows using the installed local speech engine.
# No headset audio is involved. Keep these WAVs in the ignored staging folder.
param([Parameter(Mandatory)][string]$Destination)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Speech
$destinationPath = (New-Item -ItemType Directory -Force $Destination).FullName
$speaker = [System.Speech.Synthesis.SpeechSynthesizer]::new()
try {
    $speaker.Rate = -1
    $audioFormat = [System.Speech.AudioFormat.SpeechAudioFormatInfo]::new(
        48000, [System.Speech.AudioFormat.AudioBitsPerSample]::Sixteen,
        [System.Speech.AudioFormat.AudioChannel]::Mono)
    $phrases = [ordered]@{
        'positive.wav' = 'Hello world.'
        'negative.wav' = 'The elevator is ready.'
    }
    foreach ($fixture in $phrases.GetEnumerator()) {
        $speaker.SetOutputToWaveFile((Join-Path $destinationPath $fixture.Key), $audioFormat)
        $speaker.Speak($fixture.Value)
        $speaker.SetOutputToNull()
    }
} finally {
    $speaker.Dispose()
}
