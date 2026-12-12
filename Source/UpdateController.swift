import AppKit
import Sparkle

// Sparkle owns download verification, staging, atomic installation and relaunch.
// The app only owns preferences and the point at which it is safe to restart.
final class UpdateController: NSObject, SPUUpdaterDelegate {
    weak var app:App?
    private(set) var controller:SPUStandardUpdaterController!
    private var pendingInstallation:(()->Void)?
    private var retryTimer:Timer?
    private(set) var started=false
    init(app:App) {
        self.app=app;super.init()
        controller=SPUStandardUpdaterController(startingUpdater:false,updaterDelegate:self,userDriverDelegate:nil)
    }
    var updater:SPUUpdater {controller.updater}
    var busy:Bool {guard let app else{return true};return app.capturing || app.recording || app.recordingBusy || app.scrollCapture != nil || NSApp.modalWindow != nil}
    var hasImage:Bool {app?.canvas.image != nil}
    var canInstall:Bool {pendingInstallation != nil && !busy}
    func start() {
        guard !started else{return};started=true;controller.startUpdater()
        // Check at launch as well as Sparkle's daily schedule; never open UI for a
        // background network error or interrupt a capture/recording/dialog.
        DispatchQueue.main.asyncAfter(deadline:.now()+3){[weak self] in
            guard let self,!self.busy,self.updater.automaticallyChecksForUpdates,self.updater.canCheckForUpdates else{return}
            self.updater.checkForUpdatesInBackground()
        }
    }
    func check() {guard started,!busy,updater.canCheckForUpdates else{return};controller.checkForUpdates(nil)}
    func toggleChecks() {
        updater.automaticallyChecksForUpdates.toggle()
        if !updater.automaticallyChecksForUpdates {updater.automaticallyDownloadsUpdates=false}
    }
    func toggleDownloads() {
        updater.automaticallyDownloadsUpdates.toggle()
        if updater.automaticallyDownloadsUpdates {updater.automaticallyChecksForUpdates=true}
    }
    func installPending() {
        guard canInstall else{return}
        if hasImage {
            let alert=NSAlert();alert.messageText=L("安装更新并重新启动？")
            alert.informativeText=L("编辑器中有图片。请先保存需要保留的内容；继续将关闭当前图片并重新启动应用。")
            alert.addButton(withTitle:L("安装并重新启动"));alert.addButton(withTitle:L("取消"))
            guard alert.runModal() == .alertFirstButtonReturn else{return}
        }
        // Re-evaluate recording/capture state after the modal confirmation.
        guard !busy else{return};resumeInstallation()
    }
    private func resumeInstallation() {
        let handler=pendingInstallation;pendingInstallation=nil
        retryTimer?.invalidate();retryTimer=nil;handler?()
    }
    func updater(_ updater:SPUUpdater,mayPerform updateCheck:SPUUpdateCheck) throws {
        if busy {throw NSError(domain:"LightCapture.Update",code:1,userInfo:[NSLocalizedDescriptionKey:L("请在截图、录屏或对话框结束后检查更新。")])}
    }
    func updater(_ updater:SPUUpdater,shouldPostponeRelaunchForUpdate item:SUAppcastItem,untilInvokingBlock installHandler:@escaping ()->Void)->Bool {
        postponeInstallationIfNeeded(installHandler)
    }
    func postponeInstallationIfNeeded(_ installHandler:@escaping ()->Void)->Bool {
        guard busy || hasImage else{return false}
        pendingInstallation=installHandler
        if retryTimer == nil {
            retryTimer=Timer.scheduledTimer(withTimeInterval:2,repeats:true){[weak self] _ in
                guard let self,!self.busy,!self.hasImage else{return};self.resumeInstallation()
            }
        }
        return true
    }
    deinit {retryTimer?.invalidate()}
}

extension App {
    func updateSettingsMenuItem()->NSMenuItem {
        let root=NSMenuItem(title:L("更新设置"),action:nil,keyEquivalent:"");let menu=NSMenu()
        menu.addItem(menuItem(L("启动时自动检查更新"),#selector(toggleUpdateChecks)))
        menu.addItem(menuItem(L("自动下载并在退出时安装"),#selector(toggleUpdateDownloads)))
        menu.addItem(.separator())
        menu.addItem(menuItem(L("安装已下载更新并重新启动…"),#selector(installDownloadedUpdate)))
        root.submenu=menu;return root
    }
    @objc func checkForUpdates(){updates.check()}
    @objc func toggleUpdateChecks(){updates.toggleChecks()}
    @objc func toggleUpdateDownloads(){updates.toggleDownloads()}
    @objc func installDownloadedUpdate(){updates.installPending()}
    func validateUpdateMenuItem(_ item:NSMenuItem)->Bool? {
        if item.action == #selector(checkForUpdates) {return updates.started && !updates.busy && updates.updater.canCheckForUpdates}
        if item.action == #selector(toggleUpdateChecks) {item.state=updates.updater.automaticallyChecksForUpdates ? .on:.off;return !updates.busy}
        if item.action == #selector(toggleUpdateDownloads) {item.state=updates.updater.automaticallyDownloadsUpdates ? .on:.off;return !updates.busy}
        if item.action == #selector(installDownloadedUpdate) {return updates.canInstall}
        return nil
    }
}
