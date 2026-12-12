// Test-only Sparkle driver. This never ships in LightCapture and never selects
// arbitrary applications: its host is the generated UpdateFixture bundle only.
import AppKit
import Sparkle
final class UpdateAutoDriver:NSObject,SPUUserDriver {
    func record(_ value:String) {
        let file=Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("driver-events.txt")
        let data=Data((value+"\n").utf8)
        if let h=try? FileHandle(forWritingTo:file) {h.seekToEndOfFile();h.write(data);try? h.close()} else {try? data.write(to:file)}
    }
    func show(_ request:SPUUpdatePermissionRequest,reply:@escaping(SUUpdatePermissionResponse)->Void){reply(SUUpdatePermissionResponse(automaticUpdateChecks:false,sendSystemProfile:false))}
    func showUserInitiatedUpdateCheck(cancellation:@escaping()->Void){record("check")}
    func showUpdateFound(with appcastItem:SUAppcastItem,state:SPUUserUpdateState,reply:@escaping(SPUUserUpdateChoice)->Void){record("found");if Bundle.main.object(forInfoDictionaryKey:"LightCaptureCancelUpdateTest") as? Bool == true {record("cancelled");reply(.dismiss);DispatchQueue.main.asyncAfter(deadline:.now()+0.2){NSApp.terminate(nil)}} else {reply(.install)}}
    func showUpdateReleaseNotes(with downloadData:SPUDownloadData){}
    func showUpdateReleaseNotesFailedToDownloadWithError(_ error:Error){record("notes-error")}
    func showUpdateNotFoundWithError(_ error:Error,acknowledgement:@escaping()->Void){record("not-found: \(error)");acknowledgement();NSApp.terminate(nil)}
    func showUpdaterError(_ error:Error,acknowledgement:@escaping()->Void){record("error: \(error)");acknowledgement();NSApp.terminate(nil)}
    func showDownloadInitiated(cancellation:@escaping()->Void){record("download")}
    func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength:UInt64){}
    func showDownloadDidReceiveData(ofLength length:UInt64){}
    func showDownloadDidStartExtractingUpdate(){record("extract")}
    func showExtractionReceivedProgress(_ progress:Double){}
    func showReady(toInstallAndRelaunch reply:@escaping(SPUUserUpdateChoice)->Void){record("ready");reply(.install)}
    func showInstallingUpdate(withApplicationTerminated applicationTerminated:Bool,retryTerminatingApplication:@escaping()->Void){record("installing \(applicationTerminated)");if !applicationTerminated {DispatchQueue.main.async{NSApp.terminate(nil)}}}
    func showUpdateInstalledAndRelaunched(_ relaunched:Bool,acknowledgement:@escaping()->Void){record("finished \(relaunched)");acknowledgement()}
    func dismissUpdateInstallation(){record("dismiss")}
}
