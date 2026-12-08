"""Decode test media and inspect timing without relying on compressed B-frame PTS order."""
import array, json, math, pathlib, subprocess, sys
files=[pathlib.Path(x) for x in sys.argv[1:]]
rows=[]
for path in files:
    probe=subprocess.run(['ffprobe','-v','error','-show_streams','-show_format','-of','json',str(path)],capture_output=True,text=True)
    if probe.returncode:
        rows.append({'path':str(path),'probeError':probe.stderr});continue
    metadata=json.loads(probe.stdout)
    decode=subprocess.run(['ffmpeg','-v','error','-i',str(path),'-fps_mode','passthrough','-enc_time_base:v','demux','-f','null','-'],capture_output=True,text=True)
    frames=subprocess.run(['ffprobe','-v','error','-select_streams','v:0','-show_entries','frame=best_effort_timestamp_time','-of','json',str(path)],capture_output=True,text=True)
    times=[float(f['best_effort_timestamp_time']) for f in json.loads(frames.stdout).get('frames',[]) if 'best_effort_timestamp_time' in f]
    row={'path':str(path),'probe':metadata,'decodeExit':decode.returncode,'decodeErrors':decode.stderr,'decodedFrameCount':len(times),'decodedPTSIncreasing':all(a<b for a,b in zip(times,times[1:]))}
    if any(s['codec_type']=='audio' for s in metadata['streams']):
        pcm=subprocess.run(['ffmpeg','-v','error','-i',str(path),'-map','0:a:0','-ac','1','-ar','48000','-f','f32le','-'],capture_output=True,check=True)
        samples=array.array('f');samples.frombytes(pcm.stdout)
        rms=math.sqrt(sum(x*x for x in samples)/max(1,len(samples)))
        block=samples[len(samples)//2:len(samples)//2+48000]
        amplitude=2/max(1,len(block))*abs(sum(x*complex(math.cos(-2*math.pi*1000*i/48000),math.sin(-2*math.pi*1000*i/48000)) for i,x in enumerate(block)))
        row.update(audioRMS=rms,tone1000HzAmplitude=amplitude)
    rows.append(row)
print(json.dumps(rows,indent=2))
