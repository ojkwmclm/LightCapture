import AppKit
@MainActor func extendedAppTests() async throws->[String] {
 let application=NSApplication.shared;application.setActivationPolicy(.regular)
 let app=App();app.buildWindow();app.buildPanel();app.buildStatus()
 defer{app.window.orderOut(nil);app.panel.orderOut(nil);NSStatusBar.system.removeStatusItem(app.status)}
 var checks:[String]=[]
 app.panel.orderOut(nil);app.window.orderOut(nil);app.capturing=true
 app.wakeExistingInstance()
 checks.append(app.panel.isVisible ? "FAIL CAP-08 INS-02 reopening during screenshot shows quick bar inside pending capture":"PASS CAP-08 INS-02 reopening preserves hidden quick bar while capture pending")
 app.capturing=false;app.panel.orderOut(nil)
 let c=CGContext(data:nil,width:100,height:100,bitsPerComponent:8,bytesPerRow:400,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
 c.setFillColor(NSColor.white.cgColor);c.fill(CGRect(x:0,y:0,width:100,height:100));let image=NSImage(cgImage:c.makeImage()!,size:NSSize(width:100,height:100));app.canvas.setImage(image)
 let failed=NSPasteboard.withUniqueName();defer{failed.releaseGlobally()};let data=app.canvas.imageData()!
 var clears=0,writes=0,errors=0
 app.screenshotPasteboardWriter={_,pb in clears+=1;pb.clearContents();writes+=1;return false}
 app.completeCapturedScreenshot(data,restoring:.quickBar,to:failed,onFailure:{_ in errors+=1})
 assert(clears==1 && writes==1 && errors==1 && !app.capturing && app.panel.isVisible)
 checks.append("PASS CAP-09 injected clipboard write failure reports one error, clears prior test clipboard and restores quick bar; no false success")
 // Run the real App.capture recovery path with controlled child processes.
 for stage in 0..<3 {
  var errors=0,launches=0,job:CaptureProcessJob?
  app.screenshotErrorHandler={_ in errors+=1}
  app.screenshotProcessFactory={_,url,done in
   launches+=1;try! Data("temporary-output".utf8).write(to:url)
   let executable=stage==0 ? "/not-a-real-capture-tool":(stage==1 ? "/usr/bin/false":"/bin/sleep")
   let args=stage==2 ? ["5"]:[]
   let result=CaptureProcessJob(executable:URL(fileURLWithPath:executable),arguments:args,url:url,timeout:0.03,killGrace:0.02,completion:done);job=result;return result
  }
  app.showEditor();let original=app.canvas.imageData()
  app.capture([],restoring:.editor);app.capture([],restoring:.editor);app.capture([],restoring:.editor)
  let deadline=Date().addingTimeInterval(3)
  while (app.capturing || errors==0) && Date()<deadline {try await Task.sleep(nanoseconds:5_000_000)}
  assert(!app.capturing && errors==1 && launches==1 && app.screenshotJob==nil && app.window.isVisible && app.canvas.imageData()==original)
  assert(!job!.process.isRunning && !FileManager.default.fileExists(atPath:job!.url.path))
 }
 checks.append("PASS INT-10 CAP-06 CAP-07 CAP-08 real App.capture launch/exit/timeout failure restores editor flags/image, calls error once, removes child/temp; triple triggers launch once")
 app.screenshotErrorHandler=nil
 let pb=NSPasteboard.withUniqueName();defer{pb.releaseGlobally()}
 let source=Canvas(frame:.zero),target=Canvas(frame:.zero);source.setImage(image);target.setImage(image)
 for tool in [Tool.arrow,.box,.oval,.pen,.highlight,.text,.step,.redact] {
  let mark=Mark(tool:tool,points:[NSPoint(x:10,y:10),NSPoint(x:70,y:70)],color:NSColor(srgbRed:0.7,green:0.2,blue:0.3,alpha:0.4),width:7,text:"中文Test123")
  source.marks=[mark];source.selectMark(0);pb.clearContents();assert(pb.setData(MarkClipboard.encode(source.selectedMark!)!,forType:MarkClipboard.type))
  let decoded=MarkClipboard.decode(pb.data(forType:MarkClipboard.type))!;assert(target.pasteMark(decoded,offset:5));let result=target.marks.last!
  assert(result.tool==tool && result.width==7 && result.text==mark.text && abs(result.color.alphaComponent-0.4)<1e-6)
  assert(target.beginObjectDrag(at:result.points[0]));target.dragObject(to:NSPoint(x:20,y:20));target.endObjectDrag()
 }
 checks.append("PASS INT-03 independent source and target canvases preserve all8 annotation types text RGBA width; pasted objects remain movable")
 return checks
}
