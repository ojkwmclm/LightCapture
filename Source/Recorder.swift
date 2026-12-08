import AppKit
import ScreenCaptureKit
import AVFoundation

enum RecordingAudio: Int, CaseIterable {
    case none, system, microphone, both
    var title: String { [L("不录声音"), L("电脑声音"), L("麦克风"), L("电脑声音＋麦克风")][rawValue] }
    var includesSystem: Bool { self == .system || self == .both }
    var includesMicrophone: Bool { self == .microphone || self == .both }
}

@MainActor final class Recorder {
    let lifecycle=RecordingLifecycle()
    var isRecording:Bool {lifecycle.isRecording}
    func start(to url:URL,audio:RecordingAudio = .none,target:RecordingTarget,completion:@escaping @MainActor (Result<URL,Error>)->Void) async throws {
        try await lifecycle.start(to:url,makeBackend:{try await self.makeBackend(to:url,audio:audio,target:target)},completion:completion)
    }
    func stop() async throws {lifecycle.stop()}
    private func makeBackend(to url:URL,audio:RecordingAudio,target:RecordingTarget) async throws->RecordingBackend {
        if audio.includesMicrophone {
            let allowed: Bool
            switch AVCaptureDevice.authorizationStatus(for:.audio) {
            case .authorized: allowed=true
            case .notDetermined: allowed=await AVCaptureDevice.requestAccess(for:.audio)
            default: allowed=false
            }
            guard allowed else {
                throw NSError(domain:"LightCapture",code:3,userInfo:[NSLocalizedDescriptionKey:L("未获得麦克风权限。请在系统设置 → 隐私与安全性 → 麦克风中允许LightCapture，或选择电脑声音／不录声音。")])
            }
            guard AVCaptureDevice.default(for:.audio) != nil else{throw NSError(domain:"LightCapture",code:8,userInfo:[NSLocalizedDescriptionKey:L("未检测到可用麦克风，请连接音频设备或选择其他声音模式。")])}
        }
        let content=try await SCShareableContent.excludingDesktopWindows(false,onScreenWindowsOnly:true)
        let excluded=content.applications.filter{$0.processID == getpid()}
        let filter:SCContentFilter
        var crop:CGRect?
        switch target {
        case .display(let chosen,let selectedRect):
            guard let display=content.displays.first(where:{$0.displayID==chosen.displayID}) else{throw NSError(domain:"LightCapture",code:5,userInfo:[NSLocalizedDescriptionKey:L("目标显示器已断开，请重新选择。")])}
            filter=SCContentFilter(display:display,excludingApplications:excluded,exceptingWindows:[])
            if let selectedRect {
                let clipped=selectedRect.intersection(CGRect(origin:.zero,size:display.frame.size))
                guard !clipped.isNull,clipped.width>=16,clipped.height>=16 else{throw NSError(domain:"LightCapture",code:6,userInfo:[NSLocalizedDescriptionKey:L("录制区域已超出屏幕，请重新选择。")])}
                crop=clipped
            }
        case .window(let chosen):
            guard let window=content.windows.first(where:{$0.windowID==chosen.windowID}) else{throw NSError(domain:"LightCapture",code:7,userInfo:[NSLocalizedDescriptionKey:L("目标窗口已关闭，请重新选择。")])}
            filter=SCContentFilter(desktopIndependentWindow:window)
        }
        let size=crop?.size ?? filter.contentRect.size
        let scale=CGFloat(filter.pointPixelScale)
        let config=SCStreamConfiguration()
        config.width=max(2,Int(size.width*scale)/2*2);config.height=max(2,Int(size.height*scale)/2*2)
        if let crop {config.sourceRect=crop}
        config.ignoreShadowsSingleWindow=true
        config.minimumFrameInterval=CMTime(value:1,timescale:30);config.showsCursor=true;config.capturesAudio=audio.includesSystem
        config.captureMicrophone=audio.includesMicrophone
        config.excludesCurrentProcessAudio=true
        config.sampleRate=48000;config.channelCount=2
        let recording=SCRecordingOutputConfiguration();recording.outputURL=url;recording.videoCodecType = .h264;recording.outputFileType = .mp4
        if #available(macOS 27.0, *) {recording.mixesAudioWithMicrophone=true}
        return NativeRecordingBackend(filter:filter,configuration:config,recording:recording,url:url)
    }
}
// Each delegate belongs to one stream/output pair. It never reads a later session's state.
@MainActor final class NativeRecordingBackend:NSObject,RecordingBackend,SCRecordingOutputDelegate,SCStreamDelegate {
    var onEvent:((RecordingBackendEvent)->Void)?
    private var stream:SCStream!
    private var output:SCRecordingOutput!
    private var attached=false,startAttempted=false,stopped=false
    private var startTask:Task<Void,Error>?
    private var stopTask:Task<Void,Error>?
    private let url:URL
    init(filter:SCContentFilter,configuration:SCStreamConfiguration,recording:SCRecordingOutputConfiguration,url:URL){
        self.url=url;super.init()
        output=SCRecordingOutput(configuration:recording,delegate:self)
        stream=SCStream(filter:filter,configuration:configuration,delegate:self)
    }
    func start() async throws {
        try stream.addRecordingOutput(output);attached=true;startAttempted=true
        let task=Task{try await stream.startCapture()};startTask=task
        try await task.value
    }
    func stop() async throws {
        guard startAttempted,!stopped else{return}
        if let stopTask {try await stopTask.value;return}
        let task=Task { @MainActor in
            // A late start must settle before stop is considered confirmed.
            if let startTask {try? await startTask.value}
            if !stopped {try await stream.stopCapture();stopped=true}
        }
        stopTask=task
        do{try await task.value}catch{stopTask=nil;throw error}
    }
    func detach() throws {
        if attached {try stream.removeRecordingOutput(output);attached=false}
        onEvent=nil
    }
    func validate() async throws {
        guard let size=(try? FileManager.default.attributesOfItem(atPath:url.path)[.size]) as? NSNumber,size.intValue>0 else{throw RecordingFailure.invalidFile}
        let asset=AVURLAsset(url:url)
        let duration=try await asset.load(.duration)
        let video=try await asset.loadTracks(withMediaType:.video)
        guard duration.seconds.isFinite,duration.seconds>0,!video.isEmpty else{throw RecordingFailure.invalidFile}
        let reader=try AVAssetReader(asset:asset)
        let track=AVAssetReaderTrackOutput(track:video[0],outputSettings:[kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA])
        guard reader.canAdd(track) else{throw RecordingFailure.invalidFile}
        reader.add(track)
        guard reader.startReading() else{throw reader.error ?? RecordingFailure.invalidFile}
        defer{reader.cancelReading()}
        guard track.copyNextSampleBuffer() != nil else{throw reader.error ?? RecordingFailure.invalidFile}
    }
    nonisolated func recordingOutputDidFinishRecording(_ recordingOutput:SCRecordingOutput){Task{@MainActor [weak self] in guard let self,self.output === recordingOutput else{return};self.onEvent?(.finished)}}
    nonisolated func recordingOutput(_ recordingOutput:SCRecordingOutput,didFailWithError error:Error){Task{@MainActor [weak self] in guard let self,self.output === recordingOutput else{return};self.onEvent?(.failed(error))}}
    nonisolated func stream(_ stream:SCStream,didStopWithError error:Error){Task{@MainActor [weak self] in guard let self,self.stream === stream else{return};self.stopped=true;self.onEvent?(.failed(error))}}
}
