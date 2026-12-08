import AppKit
final class RecordingFixture:NSObject,NSApplicationDelegate {
 var window:NSWindow!,sound:NSSound?
 func applicationDidFinishLaunching(_ note:Notification){
  NSApp.setActivationPolicy(.regular)
  let menu=NSMenu(),item=NSMenuItem();menu.addItem(item);let submenu=NSMenu();submenu.addItem(withTitle:"Quit Test Fixture",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q");item.submenu=submenu;NSApp.mainMenu=menu
  window=NSWindow(contentRect:NSRect(x:250,y:200,width:640,height:360),styleMask:[.titled,.closable],backing:.buffered,defer:false);window.isReleasedWhenClosed=false;window.title="LightCapture generated external audio fixture"
  let label=NSTextField(labelWithString:"Generated 1000 Hz audio — test content only");label.frame=NSRect(x:20,y:150,width:600,height:40);window.contentView!.addSubview(label)
  window.makeKeyAndOrderFront(nil)
  if let url=Bundle.main.url(forResource:"tone",withExtension:"wav") {sound=NSSound(contentsOf:url,byReference:true);sound?.loops=true;sound?.volume=0.15;sound?.play()}
 }
 func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool {true}
}
let app=NSApplication.shared,fixture=RecordingFixture();app.delegate=fixture;app.run()
