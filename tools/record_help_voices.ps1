# Records real spoken "Help!" cries with Windows' built-in text-to-speech voices,
# saving them over the synthesized ones in ..\audio (same file names, so the game
# uses them automatically). Run it with "Record Help Voices.bat" in this folder.
#
# Works best with English voices. If it says none were found:
#   Settings > Time & language > Speech > Manage voices > Add voices > English (United States)
# then run it again.

Add-Type -AssemblyName System.Speech
$audio = Join-Path $PSScriptRoot "..\audio"
$synth = New-Object System.Speech.Synthesis.SpeechSynthesizer
$voices = @($synth.GetInstalledVoices() | Where-Object { $_.Enabled } | ForEach-Object { $_.VoiceInfo })

Write-Host "Voices on this computer:"
$voices | ForEach-Object { Write-Host ("  - {0}  ({1}, {2})" -f $_.Name, $_.Culture.Name, $_.Gender) }

$english = @($voices | Where-Object { $_.Culture.Name -like "en*" })
if ($english.Count -eq 0) {
    Write-Host ""
    Write-Host "No English voice found, so the cries will have an accent."
    Write-Host "To add one: Settings > Time & language > Speech > Add voices > English (United States)."
    $english = $voices
}
$male = $english | Where-Object { $_.Gender -eq "Male" } | Select-Object -First 1
$female = $english | Where-Object { $_.Gender -eq "Female" } | Select-Object -First 1
if (-not $male) { $male = $english | Select-Object -First 1 }
if (-not $female) { $female = $english | Select-Object -First 1 }

$format = New-Object System.Speech.AudioFormat.SpeechAudioFormatInfo(22050,
    [System.Speech.AudioFormat.AudioBitsPerSample]::Sixteen, [System.Speech.AudioFormat.AudioChannel]::Mono)

function Record($voice, $file, $text, $pitch, $rate) {
    $synth.SelectVoice($voice.Name)
    $synth.Volume = 100
    $path = Join-Path $audio "$file.wav"
    $synth.SetOutputToWaveFile($path, $format)
    $lang = $voice.Culture.Name
    $ssml = "<speak version='1.0' xmlns='http://www.w3.org/2001/10/synthesis' xml:lang='$lang'>" +
            "<prosody pitch='$pitch' rate='$rate' volume='x-loud'>$text</prosody></speak>"
    $synth.SpeakSsml($ssml)
    $synth.SetOutputToNull()
    Write-Host "  recorded $file.wav  ($($voice.Name))"
}

Write-Host ""
Write-Host "Recording cries for help..."
# Men (also used by firefighters)
Record $male   "help_man_1"   "Help!"                  "high"   "fast"
Record $male   "help_man_2"   "Help! Help!"            "high"   "fast"
Record $male   "help_man_3"   "Heeelp! Help me!"       "x-high" "medium"
# Women (also used by spotters and the heroine on the roof)
Record $female "help_woman_1" "Help!"                  "high"   "fast"
Record $female "help_woman_2" "Help! Help!"            "high"   "fast"
Record $female "help_woman_3" "Heeelp! Somebody help!" "x-high" "medium"
# Children: the female voice, pitched as high as it goes
Record $female "help_child_1" "Help!"                  "x-high" "fast"
Record $female "help_child_2" "Help! Help me!"         "x-high" "fast"
Record $female "help_child_3" "Heeelp!"                "x-high" "medium"

Write-Host ""
Write-Host "Done. Switch back to Godot: it imports the new sounds automatically."
