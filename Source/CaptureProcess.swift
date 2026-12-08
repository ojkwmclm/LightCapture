import AppKit
import Darwin

enum CaptureProcessError:LocalizedError {
    case timeout,failed,cancelled
    var errorDescription:String? {
        switch self {
        case .timeout:return L("截图超时，已停止并恢复界面。")
        case .failed:return L("截图失败，请检查屏幕录制权限后重试。")
        case .cancelled:return L("截图已取消")
        }
    }
}
// Main-thread owner; all exit, launch-error, cancellation and deadline paths converge once.
final class CaptureProcessJob {
    let process=Process()
    let url:URL
    private let timeout:Double,killGrace:Double
    private var deadline:DispatchWorkItem?,killTask:DispatchWorkItem?
    private var completed=false,timedOut=false,cancelled=false
    private let completion:(Result<Data,Error>)->Void
    init(executable:URL=URL(fileURLWithPath:"/usr/sbin/screencapture"),arguments:[String],url:URL,timeout:Double=15,killGrace:Double=1,completion:@escaping (Result<Data,Error>)->Void){
        self.url=url;self.timeout=timeout;self.killGrace=killGrace;self.completion=completion
        process.executableURL=executable;process.arguments=arguments;process.standardError=FileHandle.nullDevice
    }
    func run(){
        process.terminationHandler={ [self] p in DispatchQueue.main.async{self.exited(p.terminationStatus)}}
        do {
            try process.run()
            let task=DispatchWorkItem{ [weak self] in guard let self,!self.completed else{return};self.timedOut=true;self.terminate()}
            deadline=task;DispatchQueue.main.asyncAfter(deadline:.now()+timeout,execute:task)
        }catch{finish(.failure(error))}
    }
    func cancel(){guard !completed else{return};cancelled=true;terminate()}
    private func terminate(){
        guard process.isRunning else{return}
        process.terminate()
        let task=DispatchWorkItem{ [weak self] in
            guard let self,!self.completed,self.process.isRunning else{return}
            kill(self.process.processIdentifier,SIGKILL)
        }
        killTask=task;DispatchQueue.main.asyncAfter(deadline:.now()+killGrace,execute:task)
    }
    private func exited(_ status:Int32){
        if cancelled {finish(.failure(CaptureProcessError.cancelled))}
        else if timedOut {finish(.failure(CaptureProcessError.timeout))}
        else if status==0,let data=try? Data(contentsOf:url){finish(.success(data))}
        else{finish(.failure(CaptureProcessError.failed))}
    }
    private func finish(_ result:Result<Data,Error>){
        guard !completed else{return};completed=true
        deadline?.cancel();killTask?.cancel();deadline=nil;killTask=nil;process.terminationHandler=nil
        try? FileManager.default.removeItem(at:url)
        completion(result)
    }
}
