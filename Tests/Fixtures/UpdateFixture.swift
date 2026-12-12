import AppKit
import Sparkle
final class UpdateFixture:NSObject,NSApplicationDelegate,SPUUpdaterDelegate {
    var controller:SPUStandardUpdaterController!
    var autoUpdater:SPUUpdater?
    var autoDriver:UpdateAutoDriver?
    var window:NSWindow!
    func applicationDidFinishLaunching(_ note:Notification) {
        let version=Bundle.main.object(forInfoDictionaryKey:"CFBundleVersion") as! String
        let marker=Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("launched-version-\(version).txt")
        let launch:[String:Any]=["build":version,"pid":getpid(),"bundlePath":Bundle.main.bundlePath]
        try? JSONSerialization.data(withJSONObject:launch,options:.sortedKeys).write(to:marker)
        let automatic=Bundle.main.object(forInfoDictionaryKey:"LightCaptureAutoTest") as? Bool == true
        NSApp.setActivationPolicy(automatic ? .accessory:.regular)
        let menu=NSMenu(),item=NSMenuItem(),sub=NSMenu();menu.addItem(item)
        let check=NSMenuItem(title:"Check for Updates",action:#selector(checkUpdate),keyEquivalent:"");check.target=self;sub.addItem(check)
        sub.addItem(withTitle:"Quit Test",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q");item.submenu=sub;NSApp.mainMenu=menu
        window=NSWindow(contentRect:NSRect(x:400,y:300,width:430,height:180),styleMask:[.titled,.closable],backing:.buffered,defer:false);window.isReleasedWhenClosed=false;window.title="LightCapture Update Test"
        let label=NSTextField(labelWithString:"GENERATED UPDATE TEST — VERSION \(version)");label.frame=NSRect(x:20,y:70,width:390,height:30);window.contentView!.addSubview(label);window.center();if !automatic {window.makeKeyAndOrderFront(nil)}
        if automatic {
            if version==(Bundle.main.object(forInfoDictionaryKey:"LightCaptureTestInitialBuild") as? String ?? "1") || CommandLine.arguments.contains("--run-update-again") {
                let driver=UpdateAutoDriver();autoDriver=driver
                let updater=SPUUpdater(hostBundle:Bundle.main,applicationBundle:Bundle.main,userDriver:driver,delegate:self);autoUpdater=updater
                do {try updater.start();DispatchQueue.main.asyncAfter(deadline:.now()+1){if Bundle.main.object(forInfoDictionaryKey:"LightCaptureInstallOnQuitTest") as? Bool == true {if updater.canCheckForUpdates {updater.checkForUpdatesInBackground()}} else {updater.checkForUpdates()}}}catch{driver.record("start-error: \(error)");NSApp.terminate(nil)}
            } else {DispatchQueue.main.asyncAfter(deadline:.now()+1){NSApp.terminate(nil)}}
            return
        }
        controller=SPUStandardUpdaterController(startingUpdater:true,updaterDelegate:nil,userDriverDelegate:nil)
        NSApp.activate(ignoringOtherApps:true)
        if version=="1" {DispatchQueue.main.asyncAfter(deadline:.now()+1){self.checkUpdate()}}
    }
    func updater(_ updater:SPUUpdater,willInstallUpdateOnQuit item:SUAppcastItem,immediateInstallationBlock:@escaping()->Void)->Bool {
        autoDriver?.record("staged-on-quit")
        DispatchQueue.main.asyncAfter(deadline:.now()+0.2){NSApp.terminate(nil)}
        return false
    }
    @objc func checkUpdate(){controller.checkForUpdates(nil)}
}
@main struct FixtureMain {static func main(){let application=NSApplication.shared,delegate=UpdateFixture();application.delegate=delegate;application.run()}}
