"""Offline, role-specific replacements. Leave the old pack for audit/fallback."""
import json,re,subprocess,tempfile
from pathlib import Path
import imageio_ffmpeg

ROOT=Path(__file__).resolve().parents[2]
DEST=ROOT/'game/art/audio/voices/dry_v20261209'
ROLES={
 'linxi_center_granny':('晒药婆婆','Microsoft Huihui Desktop',-2,.86),
 'interior_inn_traveler_chatter':('行脚客','Microsoft Huihui Desktop',0,.99),
 **{'ch1_s2_vegetable_vendor'+suffix:('卖菜大婶','Microsoft Huihui Desktop',-1,.91)
    for suffix in ('','_waiting','_turnin','_done')},
 **{'ch1_s2_crying_woman'+suffix:('焦急妇人','Microsoft Huihui Desktop',0,.93)
    for suffix in ('','_waiting','_turnin','_done')},
}
PS=r"""
$job = Get-Content -Raw -Encoding UTF8 -LiteralPath $env:YUNYING_DRY_VOICE_JOB | ConvertFrom-Json
Add-Type -AssemblyName System.Speech
$s = New-Object System.Speech.Synthesis.SpeechSynthesizer
try {
  $s.SelectVoice($job.voice)
  $s.Rate = $job.rate
  $s.SetOutputToWaveFile($job.wave)
  $s.Speak($job.text)
} finally { $s.Dispose() }
"""
def main():
    import os
    ff=imageio_ffmpeg.get_ffmpeg_exe()
    with tempfile.TemporaryDirectory() as tmp:
        work=Path(tmp)
        for dialog,(speaker,voice,rate,pitch) in ROLES.items():
            source=(ROOT/'game/data/dialogs'/f'{dialog}.tres').read_text('utf8')
            for block in re.split(r'(?m)^\[',source):
                get=lambda name: re.search(rf'(?m)^{name}\s*=\s*&?("(?:[^"\\]|\\.)*")',block)
                if not get('speaker') or json.loads(get('speaker')[1])!=speaker:continue
                node=json.loads(get('node_id')[1]);line=json.loads(get('text')[1])
                line=re.sub(r'\[/?[^\]]+\]', '', line)
                line=re.sub(r'\s*\n\s*', '，', line).replace('……','，').replace('——','。')
                parts=re.split(r'([。！？])',line)
                spec={'voice':voice,'rate':rate,'wave':str(work/'take.wav'),'text':''.join(parts)}
                task=work/'task.json';task.write_text(json.dumps(spec,ensure_ascii=False),'utf8')
                subprocess.run(['powershell','-NoProfile','-Command',PS],env=dict(os.environ,YUNYING_DRY_VOICE_JOB=str(task)),check=True)
                dest=DEST/dialog/(node+'.mp3');dest.parent.mkdir(parents=True,exist_ok=True)
                filters=f'highpass=f=85,asetrate=22050*{pitch},aresample=22050,atempo={1/pitch:.7f},lowpass=f=7600,volume=-1.5dB'
                subprocess.run([ff,'-v','error','-y','-i',str(work/'take.wav'),'-af',filters,'-ac','1','-c:a','libmp3lame','-b:a','96k',str(dest)],check=True)
                print(dialog,node,dest.stat().st_size,flush=True)
if __name__=='__main__':main()
