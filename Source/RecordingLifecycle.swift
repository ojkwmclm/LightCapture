import Foundation

@MainActor protocol RecordingBackend:AnyObject {
    var onEvent:((RecordingBackendEvent)->Void)? {get set}
    func start() async throws
    func stop() async throws
    func detach() throws
    func validate() async throws
}
enum RecordingBackendEvent {case finished,failed(Error)}
enum RecordingFailure:LocalizedError {
    case busy,restartRequired,startEnded,stopTimeout,invalidFile
    var errorDescription:String? {
        switch self {
        case .busy:return L("录屏尚未完成，请稍后重试。")
        case .restartRequired:return L("无法确认旧录屏已停止。请退出LightCapture后重新打开，再开始录制。")
        case .startEnded:return L("录屏在启动期间已结束，请重新开始。")
        case .stopTimeout:return L("停止录屏超时，未确认视频已保存。")
        case .invalidFile:return L("录屏文件不完整或无法读取，未确认保存成功。")
        }
    }
}
// A bounded wait does not wait for an uncooperative child task to finish after cancellation.
// Callers must quarantine a backend if its stop cannot be confirmed.
@MainActor private final class RecordingRace {
    var continuation:CheckedContinuation<Void,Error>?
    var operation:Task<Void,Never>?
    var timer:Task<Void,Never>?
    func resolve(_ result:Result<Void,Error>){
        guard let continuation else{return};self.continuation=nil
        operation?.cancel();timer?.cancel();operation=nil;timer=nil
        continuation.resume(with:result)
    }
}
@MainActor func recordingBounded(seconds:Double,_ action:@escaping @MainActor () async throws->Void) async throws {
    let race=RecordingRace()
    try await withCheckedThrowingContinuation { continuation in
        race.continuation=continuation
        race.operation=Task {do{try await action();race.resolve(.success(()))}catch{race.resolve(.failure(error))}}
        race.timer=Task {do{try await Task.sleep(nanoseconds:UInt64(seconds*1_000_000_000));race.resolve(.failure(RecordingFailure.stopTimeout))}catch{}}
    }
}
@MainActor final class RecordingLifecycle {
    enum Phase {case idle,starting,recording,stopping,finishing,recovering,blocked}
    private final class Session {
        let id=UUID(),url:URL
        let completion:(Result<URL,Error>)->Void
        var backend:RecordingBackend?
        var startupError:Error?
        var outputFinished=false,stopConfirmed=false
        var deadline:Task<Void,Never>?
        init(url:URL,completion:@escaping (Result<URL,Error>)->Void){self.url=url;self.completion=completion}
    }
    private var session:Session?
    private(set) var phase:Phase = .idle
    var isRecording:Bool {phase == .recording}
    var isQuarantined:Bool {phase == .blocked}
    var stopTimeout:Double=15,cleanupTimeout:Double=5
    func start(to url:URL,makeBackend:() async throws->RecordingBackend,completion:@escaping (Result<URL,Error>)->Void) async throws {
        guard phase == .idle else{throw phase == .blocked ? RecordingFailure.restartRequired:RecordingFailure.busy}
        let s=Session(url:url,completion:completion);session=s;phase = .starting
        do {
            let backend=try await makeBackend();s.backend=backend
            backend.onEvent={ [weak self] event in self?.receive(event,sessionID:s.id) }
            try await recordingBounded(seconds:30){try await backend.start()}
            if let error=s.startupError {throw error}
            guard !s.outputFinished else{throw RecordingFailure.startEnded}
            phase = .recording
        } catch {
            let cleaned=await cleanup(s)
            if cleaned {release(s)}else{phase = .blocked}
            throw cleaned ? error:RecordingFailure.restartRequired
        }
    }
    // Stop is idempotent. Completion, including errors, is delivered through this session only.
    func stop(){
        guard let s=session,phase == .recording else{return}
        phase = .stopping
        let timeout=stopTimeout
        s.deadline=Task{ [weak self] in
            do{try await Task.sleep(nanoseconds:UInt64(timeout*1_000_000_000))}catch{return}
            self?.fail(s,RecordingFailure.stopTimeout)
        }
        Task{ [weak self] in
            do {
                try await s.backend?.stop()
                guard let self,self.session === s,self.phase == .stopping else{return}
                s.stopConfirmed=true;self.finalizeIfReady(s)
            }catch{self?.fail(s,error)}
        }
    }
    func receive(_ event:RecordingBackendEvent,sessionID:UUID){
        guard let s=session,s.id==sessionID else{return}
        switch event {
        case .finished:
            s.outputFinished=true
            if phase == .recording {stop()}
            finalizeIfReady(s)
        case .failed(let error):
            if phase == .starting {s.startupError=error}else{fail(s,error)}
        }
    }
    private func finalizeIfReady(_ s:Session){
        guard session === s,phase == .stopping,s.outputFinished,s.stopConfirmed,let backend=s.backend else{return}
        phase = .finishing
        Task{ [weak self] in
            do {
                try await backend.validate()
                guard let self,self.session === s,self.phase == .finishing else{return}
                try backend.detach();self.release(s);s.completion(.success(s.url))
            }catch{self?.fail(s,error)}
        }
    }
    private func fail(_ s:Session,_ error:Error){
        guard session === s,[Phase.recording,.stopping,.finishing].contains(phase) else{return}
        phase = .recovering;s.deadline?.cancel();s.deadline=nil
        Task{ [weak self] in
            guard let self else{return}
            let cleaned=await self.cleanup(s)
            guard self.session === s else{return}
            if cleaned {self.release(s)}else{self.phase = .blocked}
            s.completion(.failure(cleaned ? error:RecordingFailure.restartRequired))
        }
    }
    private func cleanup(_ s:Session) async->Bool {
        s.deadline?.cancel();s.deadline=nil
        guard let backend=s.backend else{return true}
        backend.onEvent=nil
        do {
            try await recordingBounded(seconds:cleanupTimeout){try await backend.stop()}
            try backend.detach()
            return true
        }catch{return false}
    }
    private func release(_ s:Session){
        guard session === s else{return}
        s.deadline?.cancel();s.deadline=nil;s.backend?.onEvent=nil;s.backend=nil
        session=nil;phase = .idle
    }
}
