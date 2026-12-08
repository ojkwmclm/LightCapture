import AppKit
import ScreenCaptureKit
import AVFoundation

// Explicit test executable only: uses its own generated timecode window.
// Never linked into the installed app by build.sh.
@MainActor func extendedRecordingTests() async throws {
    let env=ProcessInfo.processInfo.environment
    let folder=URL(fileURLWithPath:env["LIGHTCAPTURE_EXTENDED_OUTPUT"] ?? "/tmp/LightCapture-extended")
    try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
    let window=NSWindow(contentRect:NSRect(x:200,y:200,width:640,height:360),styleMask:[.titled,.closable],backing:.buffered,defer:false)
    window.title="LightCapture isolated native validation";window.isReleasedWhenClosed=false
    let label=NSTextField(labelWithString:"Generated recording fixture")
    label.frame=NSRect(x:20,y:130,width:600,height:100);label.font = .monospacedSystemFont(ofSize:28,weight:.medium)
    window.contentView!.wantsLayer=true;window.contentView!.layer?.backgroundColor=NSColor.white.cgColor;window.contentView!.addSubview(label)
    NSApp.setActivationPolicy(.regular);window.makeKeyAndOrderFront(nil)
    let began=Date()
    let timer=Timer.scheduledTimer(withTimeInterval:0.05,repeats:true){_ in
        let elapsed=Date().timeIntervalSince(began)
        label.stringValue=String(format:"TIMECODE %.2f s\nGenerated test content",elapsed)
        window.contentView!.layer?.backgroundColor=(Int(elapsed)%2==0 ? NSColor.white:NSColor.lightGray).cgColor
    }
    defer{timer.invalidate();window.close()}
    try await Task.sleep(nanoseconds:300_000_000)
    let content=try await SCShareableContent.excludingDesktopWindows(false,onScreenWindowsOnly:true)
    let externalTitle=env["LIGHTCAPTURE_EXTENDED_TARGET"]
    guard let target=content.windows.first(where:{externalTitle == nil ? $0.windowID==CGWindowID(window.windowNumber):$0.title==externalTitle}) else{throw RecordingFailure.startEnded}
    let recorder=Recorder()
    var rows:[[String:Any]]=[]
    func save() throws {
        let data=try JSONSerialization.data(withJSONObject:["system":ProcessInfo.processInfo.operatingSystemVersionString,"results":rows],options:[.prettyPrinted,.sortedKeys])
        try data.write(to:folder.appendingPathComponent("native-recording.json"))
    }
    func record(_ name:String,seconds:Double,audio:RecordingAudio = .none,url:URL?=nil,closeTarget:Bool=false) async {
        let output=url ?? folder.appendingPathComponent(name+"-"+UUID().uuidString+".mp4")
        var result:Result<URL,Error>?,completedAt:Date?
        var completedBeforeManualStop=false
        let start=Date()
        do {
            try await recorder.start(to:output,audio:audio,target:.window(target)){result=$0;completedAt=Date()}
            if closeTarget {
                if externalTitle != nil {
                    let fixtureIDs=["local.lightcapture.timecodefixture","local.lightcapture.audio1k"]
                    guard fixtureIDs.contains(target.owningApplication?.bundleIdentifier ?? ""),let pid=target.owningApplication?.processID else{throw RecordingFailure.startEnded}
                    kill(pid,SIGTERM) // Only the explicitly named disposable fixture.
                }else{throw NSError(domain:"LightCaptureTest",code:1,userInfo:[NSLocalizedDescriptionKey:"An external disposable fixture is required to test actual target disappearance."])}
            }
            try await Task.sleep(nanoseconds:UInt64(seconds*1_000_000_000))
            completedBeforeManualStop=result != nil
            try await recorder.stop()
            let end=Date().addingTimeInterval(23)
            while result==nil && Date()<end {try await Task.sleep(nanoseconds:20_000_000)}
            guard let result else{throw RecordingFailure.stopTimeout}
            let saved=try result.get(),asset=AVURLAsset(url:saved)
            let duration=try await asset.load(.duration),video=try await asset.loadTracks(withMediaType:.video),audioTracks=try await asset.loadTracks(withMediaType:.audio)
            rows.append(["case":name,"outcome":"FILE","path":saved.path,"duration":duration.seconds,"videoTracks":video.count,"audioTracks":audioTracks.count,"phaseIdle":recorder.lifecycle.phase == .idle,"completedBeforeManualStop":completedBeforeManualStop,"elapsed":Date().timeIntervalSince(start)])
        }catch {
            rows.append(["case":name,"outcome":"ERROR","error":error.localizedDescription,"phaseIdle":recorder.lifecycle.phase == .idle,"quarantined":recorder.lifecycle.isQuarantined,"completedBeforeManualStop":completedBeforeManualStop,"callbackSeconds":completedAt?.timeIntervalSince(start) ?? -1,"elapsed":Date().timeIntervalSince(start)])
        }
        try? save();print("Extended recording: \(rows.last!)");fflush(stdout)
    }
    let scenario=env["LIGHTCAPTURE_EXTENDED_SCENARIO"] ?? "standard"
    if scenario=="none-short" {
        await record("REC-none-recheck",seconds:3)
    }else if scenario=="targetclose" {
        if externalTitle != nil {await record("REC-10-window-closed",seconds:3,closeTarget:true)}
    }else if scenario=="system" {
        await record("REC-02-external-system",seconds:5,audio:.system)
        if env["LIGHTCAPTURE_CLOSE_FIXTURE"]=="1" {await record("REC-10-external-target-quit",seconds:3,closeTarget:true)}
    }else if scenario=="diskfull",let volume=env["LIGHTCAPTURE_FULL_VOLUME"] {
        await record("REC-09-diskfull",seconds:5,url:URL(fileURLWithPath:volume).appendingPathComponent("diskfull.mp4"))
        await record("REC-09-recovery",seconds:2)
    }else {
        await record("REC-01-none-60s",seconds:60)
        // System-audio attribution requires a separate generated source application.
        if externalTitle != nil {await record("REC-02-external-system",seconds:5,audio:.system)}
        let readOnly=folder.appendingPathComponent("read-only",isDirectory:true)
        try FileManager.default.createDirectory(at:readOnly,withIntermediateDirectories:true)
        try FileManager.default.setAttributes([.posixPermissions:0o555],ofItemAtPath:readOnly.path)
        await record("INT-11-unwritable",seconds:1,url:readOnly.appendingPathComponent("must-not-save.mp4"))
        try FileManager.default.setAttributes([.posixPermissions:0o755],ofItemAtPath:readOnly.path)
        await record("INT-11-recovery",seconds:2)
        if externalTitle != nil {await record("REC-10-window-closed",seconds:3,closeTarget:true)}
    }
    try save()
}
