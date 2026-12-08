import AppKit

@MainActor final class FakeRecordingBackend:RecordingBackend {
    var onEvent:((RecordingBackendEvent)->Void)?
    var startError:Error?,stopError:Error?,validationError:Error?
    var startEvent:RecordingBackendEvent?
    var stops=0,detaches=0,validations=0
    var stopFailures=0
    var finishOnStop=false,hangStop=false
    var stopContinuations:[CheckedContinuation<Void,Error>]=[]
    func start() async throws {if let startError{throw startError};if let startEvent{onEvent?(startEvent)}}
    func stop() async throws {
        stops+=1
        if stopFailures>0 {stopFailures-=1;throw RecordingFailure.stopTimeout}
        if hangStop {try await withCheckedThrowingContinuation{stopContinuations.append($0)};return}
        if let stopError {throw stopError}
        if finishOnStop {onEvent?(.finished)}
    }
    func detach() throws {detaches+=1;onEvent=nil}
    func validate() async throws {validations+=1;if let validationError{throw validationError}}
}
@MainActor func reliabilityTests() async throws->[String] {
    let url=URL(fileURLWithPath:"/tmp/LightCapture-fake-only.mp4")
    let injected=NSError(domain:"LightCapture-Test",code:99)
    var checks:[String]=[]
    func wait(_ condition:@MainActor ()->Bool) async {
        let end=Date().addingTimeInterval(2)
        while !condition() && Date()<end {try? await Task.sleep(nanoseconds:2_000_000)}
        precondition(condition(),"Asynchronous test timed out")
    }
    // REC-08: preparation failure and backend-start failure have distinct cleanup requirements.
    for stage in 0..<2 {
        let lifecycle=RecordingLifecycle(),failed=FakeRecordingBackend()
        failed.startError=injected
        do{try await lifecycle.start(to:url,makeBackend:{if stage==0{throw injected};return failed}){_ in preconditionFailure()};preconditionFailure()}catch{}
        precondition(lifecycle.phase == .idle && failed.stops==(stage==0 ? 0:1) && failed.detaches==(stage==0 ? 0:1) && failed.onEvent==nil)
        let next=FakeRecordingBackend();next.finishOnStop=true
        var completed=false
        try await lifecycle.start(to:url,makeBackend:{next}){_ in completed=true}
        lifecycle.stop();await wait{completed}
        precondition(lifecycle.phase == .idle)
    }
    checks.append("REC-08 startup failure rolls back backend and allows next recording")
    // REC-05/06: keep the old event closure to reproduce a queued callback after a new start.
    let lifecycle=RecordingLifecycle(),a=FakeRecordingBackend();a.finishOnStop=true
    var countA=0,countB=0
    try await lifecycle.start(to:url,makeBackend:{a}){_ in countA+=1}
    let delayedA=a.onEvent!
    lifecycle.stop();lifecycle.stop();await wait{countA==1}
    let b=FakeRecordingBackend();b.finishOnStop=true
    try await lifecycle.start(to:url,makeBackend:{b}){_ in countB+=1}
    delayedA(.finished);delayedA(.failed(injected))
    precondition(lifecycle.isRecording && countB==0 && b.detaches==0)
    let delayedB=b.onEvent!
    lifecycle.stop();await wait{countB==1}
    delayedB(.finished);delayedB(.failed(injected))
    precondition(countA==1 && countB==1 && lifecycle.phase == .idle && b.validations==1)
    checks.append("REC-05 old session callbacks cannot complete or clear a new recording")
    checks.append("REC-06 repeated stop and completion callbacks are idempotent")
    // REC-07: stopped stream with missing output-finished event recovers as failure, never success.
    let timeout=RecordingLifecycle(),silent=FakeRecordingBackend()
    timeout.stopTimeout=0.03;timeout.cleanupTimeout=0.03
    var timeoutResult:Result<URL,Error>?
    try await timeout.start(to:url,makeBackend:{silent}){timeoutResult=$0}
    timeout.stop();await wait{timeoutResult != nil}
    if case .success?=timeoutResult {preconditionFailure()}
    precondition(timeout.phase == .idle && silent.detaches==1)
    checks.append("REC-07 missing output completion times out and reports failure after confirmed cleanup")
    // A stop that cannot be confirmed quarantines the backend instead of allowing overlap.
    let stuck=RecordingLifecycle(),hung=FakeRecordingBackend()
    stuck.stopTimeout=0.02;stuck.cleanupTimeout=0.02;hung.hangStop=true
    var blocked=false
    try await stuck.start(to:url,makeBackend:{hung}){_ in blocked=true}
    stuck.stop();await wait{blocked}
    precondition(stuck.isQuarantined && hung.detaches==0)
    do{try await stuck.start(to:url,makeBackend:{FakeRecordingBackend()}){_ in};preconditionFailure()}catch{}
    hung.stopContinuations.forEach{$0.resume()};hung.stopContinuations=[]
    checks.append("REC-07 unconfirmed stop quarantines old backend and refuses another recording")
    let stopFailure=RecordingLifecycle(),throwsOnce=FakeRecordingBackend();throwsOnce.stopFailures=1
    var stopFailureResult:Result<URL,Error>?
    try await stopFailure.start(to:url,makeBackend:{throwsOnce}){stopFailureResult=$0}
    stopFailure.stop();await wait{stopFailureResult != nil}
    if case .success?=stopFailureResult {preconditionFailure()}
    precondition(stopFailure.phase == .idle && throwsOnce.stops==2 && throwsOnce.detaches==1)
    checks.append("REC-06 stop error retries bounded cleanup without save-success or permanent busy state")
    // REC-13: a finished callback is not sufficient to announce a valid video.
    let invalid=RecordingLifecycle(),bad=FakeRecordingBackend()
    bad.finishOnStop=true;bad.validationError=RecordingFailure.invalidFile
    var invalidResult:Result<URL,Error>?
    try await invalid.start(to:url,makeBackend:{bad}){invalidResult=$0}
    invalid.stop();await wait{invalidResult != nil}
    if case .success?=invalidResult {preconditionFailure()}
    precondition(invalid.phase == .idle)
    checks.append("REC-13 unreadable recording never produces a save-success callback")
    // Early failure while start is suspended must not be overwritten with recording UI state.
    let early=RecordingLifecycle(),earlyBackend=FakeRecordingBackend();earlyBackend.startEvent = .failed(injected)
    do{try await early.start(to:url,makeBackend:{earlyBackend}){_ in preconditionFailure()};preconditionFailure()}catch{}
    precondition(early.phase == .idle && !early.isRecording)
    checks.append("REC-08 failure during startup cannot transition UI to recording")
    // Permission gate rechecks after the system request; a setting toggle is not sufficient.
    var requests=0,preflights=0
    precondition(postEventAccessAllowed(preflight:{true},request:{requests+=1;return false}) && requests==0)
    precondition(postEventAccessAllowed(preflight:{preflights+=1;return preflights>1},request:{requests+=1;return true}) && requests==1 && preflights==2)
    precondition(!postEventAccessAllowed(preflight:{false},request:{false}))
    precondition(!postEventAccessAllowed(preflight:{false},request:{true}))
    checks.append("SCR-01 SCR-03 SCR-04 SCR-07 permission gate rechecks after request and respects actual preflight")
    let directory=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
    defer{try? FileManager.default.removeItem(at:directory)}
    do{_ = try InstanceLock(path:directory.appendingPathComponent("missing/lock").path);preconditionFailure()}catch let error as NSError {precondition(error.domain==NSPOSIXErrorDomain && error.code==Int(ENOENT))}
    let link=directory.appendingPathComponent("symlink.lock")
    try FileManager.default.createSymbolicLink(at:link,withDestinationURL:directory.appendingPathComponent("target"))
    do{_ = try InstanceLock(path:link.path);preconditionFailure()}catch let error as NSError {precondition(error.code==Int(ELOOP))}
    checks.append("INS-03 lock creation errors retain errno and reject symlinks")
    testInstanceLock()
    checks.append("INS-01 INS-04 child-process lock exclusion and release")
    // Real child processes exercise timeout, ordinary failure, launch failure, and cleanup.
    func runJob(executable:String,args:[String],timeout:Double=1) async->Result<Data,Error> {
        let url=directory.appendingPathComponent(UUID().uuidString+".png")
        try! Data("temporary".utf8).write(to:url)
        var result:Result<Data,Error>?,calls=0
        let job=CaptureProcessJob(executable:URL(fileURLWithPath:executable),arguments:args,url:url,timeout:timeout,killGrace:0.02){calls+=1;result=$0}
        job.run();await wait{result != nil}
        precondition(calls==1 && !FileManager.default.fileExists(atPath:url.path) && !job.process.isRunning)
        return result!
    }
    if case .success=await runJob(executable:"/bin/sleep",args:["5"],timeout:0.02){preconditionFailure()}
    checks.append("CAP-07 actual hung child is terminated within deadline and temporary output removed")
    if case .success=await runJob(executable:"/usr/bin/false",args:[]){preconditionFailure()}
    if case .success=await runJob(executable:"/not-a-real-executable",args:[]){preconditionFailure()}
    checks.append("CAP-06 INT-10 child exit and launch errors complete once and clean temporary output")
    if case .failure=await runJob(executable:"/usr/bin/true",args:[]){preconditionFailure()}
    checks.append("INT-12 successful child output completes once and removes temporary output")
    // First-frame limits are checked before allocating a large registration bitmap.
    let context=CGContext(data:nil,width:1,height:40001,bitsPerComponent:8,bytesPerRow:4,space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    var stitcher=ScrollStitcher()
    do{_ = try stitcher.append(context.makeImage()!);preconditionFailure()}catch{}
    precondition(stitcher.count==0 && stitcher.totalHeight==0)
    checks.append("AUT-11 oversized initial scroll frame rejected without changing stitcher")
    let capture=CGRect(x:15,y:64,width:1873,height:941)
    precondition(!ScrollingCaptureController.controlsAreSafe(CGRect(x:0,y:926,width:330,height:88),capture:capture))
    precondition(!ScrollingCaptureController.controlsAreSafe(nil,capture:capture))
    precondition(ScrollingCaptureController.controlsAreSafe(CGRect(x:0,y:0,width:330,height:60),capture:capture))
    checks.append("SCR-09 SCR-15 controller title-bar geometry cannot overlap capture after Dock/reopen")
    return checks
}
