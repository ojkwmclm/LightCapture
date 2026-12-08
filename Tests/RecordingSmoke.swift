import AppKit
import ScreenCaptureKit
import AVFoundation

// Explicit CLI integration test: captures only its own generated fixture window, never user windows.
@MainActor func recordingSmokeTests() async throws {
    let folder=URL(fileURLWithPath:ProcessInfo.processInfo.environment["LIGHTCAPTURE_RECORDING_TEST_DIR"] ?? "/tmp/LightCapture-recording-smoke")
    try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
    let window=NSWindow(contentRect:NSRect(x:200,y:200,width:640,height:360),styleMask:[.titled],backing:.buffered,defer:false)
    window.title="LightCapture generated recording test";window.isReleasedWhenClosed=false
    let label=NSTextField(labelWithString:"Synthetic video test — no user content")
    label.frame=NSRect(x:20,y:140,width:600,height:60);label.font = .systemFont(ofSize:22)
    window.contentView!.wantsLayer=true;window.contentView!.layer?.backgroundColor=NSColor.white.cgColor;window.contentView!.addSubview(label)
    NSApp.setActivationPolicy(.regular);window.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true)
    defer{window.close()}
    let timer=Timer.scheduledTimer(withTimeInterval:0.1,repeats:true){_ in label.stringValue="Synthetic frame \(Date().timeIntervalSince1970)"}
    defer{timer.invalidate()}
    try await Task.sleep(nanoseconds:500_000_000)
    let content=try await SCShareableContent.excludingDesktopWindows(false,onScreenWindowsOnly:true)
    let targetTitle=ProcessInfo.processInfo.environment["LIGHTCAPTURE_TEST_WINDOW_TITLE"]
    guard let target=content.windows.first(where:{targetTitle != nil ? $0.title==targetTitle:$0.windowID==CGWindowID(window.windowNumber)}) else{throw RecordingFailure.startEnded}
    var results:[[String:Any]]=[]
    let recorder=Recorder()
    for mode in RecordingAudio.allCases {
        let url=folder.appendingPathComponent("recording-\(mode.rawValue)-\(UUID().uuidString).mp4")
        var result:Result<URL,Error>?
        do {
            try await recorder.start(to:url,audio:mode,target:.window(target)){result=$0}
            try await Task.sleep(nanoseconds:5_000_000_000)
            try await recorder.stop()
            let deadline=Date().addingTimeInterval(23)
            while result==nil && Date()<deadline {try await Task.sleep(nanoseconds:20_000_000)}
            guard let result else{throw RecordingFailure.stopTimeout}
            let saved=try result.get()
            let asset=AVURLAsset(url:saved)
            let duration=try await asset.load(.duration)
            let audio=try await asset.loadTracks(withMediaType:.audio)
            let video=try await asset.loadTracks(withMediaType:.video)
            var energies:[Double]=[]
            for track in audio {
                let reader=try AVAssetReader(asset:asset)
                let output=AVAssetReaderTrackOutput(track:track,outputSettings:[AVFormatIDKey:kAudioFormatLinearPCM,AVLinearPCMBitDepthKey:32,AVLinearPCMIsFloatKey:true,AVLinearPCMIsNonInterleaved:false])
                reader.add(output);guard reader.startReading() else{throw reader.error ?? RecordingFailure.invalidFile}
                var energy:Double=0,samples=0
                while let buffer=output.copyNextSampleBuffer(),let block=CMSampleBufferGetDataBuffer(buffer) {
                    let length=CMBlockBufferGetDataLength(block);var data=Data(count:length)
                    _=data.withUnsafeMutableBytes{CMBlockBufferCopyDataBytes(block,atOffset:0,dataLength:length,destination:$0.baseAddress!)}
                    data.withUnsafeBytes { bytes in for value in bytes.bindMemory(to:Float.self) {energy+=Double(value*value);samples+=1} }
                }
                guard reader.status == .completed else{throw reader.error ?? RecordingFailure.invalidFile}
                energies.append(samples>0 ? sqrt(energy/Double(samples)):0)
            }
            let row:[String:Any]=["mode":mode.rawValue,"status":"PASS_FILE","path":saved.path,"duration":duration.seconds,"videoTracks":video.count,"audioTracks":audio.count,"audioRMS":energies,"note":"Audio source attribution and subjective playback require separate acceptance"]
            results.append(row);print("Recording smoke mode \(mode.rawValue): \(row)")
        } catch {
            results.append(["mode":mode.rawValue,"status":"FAIL_OR_BLOCKED","error":error.localizedDescription]);print("Recording smoke mode \(mode.rawValue): \(error)")
            if recorder.lifecycle.isQuarantined {break}
        }
    }
    let data=try JSONSerialization.data(withJSONObject:["results":results,"system":ProcessInfo.processInfo.operatingSystemVersionString],options:[.prettyPrinted,.sortedKeys])
    try data.write(to:folder.appendingPathComponent("recording-smoke.json"))
}
