import AppKit
import Sparkle

@MainActor func updateTests() throws->[String] {
    let app=App();app.buildWindow();app.buildPanel();app.buildStatus()
    defer {app.window.orderOut(nil);app.panel.orderOut(nil);NSStatusBar.system.removeStatusItem(app.status)}
    let u=app.updates
    assert(u.responds(to:NSSelectorFromString("updater:mayPerformUpdateCheck:error:")))
    assert(u.responds(to:NSSelectorFromString("updater:shouldPostponeRelaunchForUpdate:untilInvokingBlock:")))
    var results=["Sparkle delegate selectors registered; tests never start the updater or make network requests"]
    for mode in 0..<3 {
        app.capturing=mode==0;app.recording=mode==1;app.recordingBusy=mode==2
        do {try u.updater(u.updater,mayPerform:.updatesInBackground);assertionFailure("Active capture allowed update check")}catch{}
        var calls=0;assert(u.postponeInstallationIfNeeded{calls+=1})
        u.installPending();assert(calls==0)
        app.capturing=false;app.recording=false;app.recordingBusy=false
        u.installPending();assert(calls==1);u.installPending();assert(calls==1)
    }
    results.append("Capture, recording and recording-finalization each block checks/restart; pending installation resumes once only")
    let context=CGContext(data:nil,width:4,height:4,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.setFillColor(NSColor.white.cgColor);context.fill(CGRect(x:0,y:0,width:4,height:4))
    app.canvas.setImage(NSImage(cgImage:context.makeImage()!,size:NSSize(width:4,height:4)))
    var calls=0;assert(u.postponeInstallationIfNeeded{calls+=1});assert(calls==0)
    app.canvas.image=nil;u.installPending();assert(calls==1)
    results.append("An editor image defers automatic restart; cleared image allows the one pending continuation")
    assert(!u.postponeInstallationIfNeeded{assertionFailure("Idle restart continuation must be owned by Sparkle")})
    let info=Bundle.main.infoDictionary!
    assert(URL(string:info["SUFeedURL"] as! String)!.scheme=="https")
    assert(Data(base64Encoded:info["SUPublicEDKey"] as! String)!.count==32)
    assert(info["SURequireSignedFeed"] as? Bool==true && info["SUVerifyUpdateBeforeExtraction"] as? Bool==true)
    results.append("Release config requires HTTPS feed, Ed25519 key, signed feed and archive verification before extraction")
    assert((info["NSUpdateSecurityPolicy"] as? [String:Any])?.count==1)
    assert(((info["NSUpdateSecurityPolicy"] as? [String:Any])?["AllowProcesses"] as? [String:Any])?.isEmpty==true)
    results.append("Ad-hoc compatibility policy grants no additional updater process access")
    return results
}
