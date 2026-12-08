import AppKit
import PDFKit

@MainActor func extendedUnitTests() async throws->[String] {
 var checks:[String]=[]
 func image(_ w:Int=800,_ h:Int=500)->NSImage {
  let c=CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
  c.setFillColor(NSColor.white.cgColor);c.fill(CGRect(x:0,y:0,width:w,height:h));return NSImage(cgImage:c.makeImage()!,size:NSSize(width:w,height:h))
 }
 let base=image(),c=Canvas(frame:NSRect(x:0,y:0,width:848,height:548));c.setImage(base)
 let valid:[String:Any]=["tool":"矩形","points":[[10.0,10.0],[100.0,80.0]],"color":[1.0,0.0,0.0,0.5],"width":4.0,"text":"测试"]
 func data(_ values:[String:Any])->Data {try! JSONSerialization.data(withJSONObject:values)}
 assert(MarkClipboard.decode(data(valid)) != nil)
 var invalid:[Data]=[Data(),Data("{broken".utf8),Data(repeating:32,count:8_000_001)]
 for (key,value) in [("tool","unknown" as Any),("tool","选择"),("tool","裁剪"),("points",[]),("points",[[1,2,3]]),("points",[[1_000_001,0]]),("points",Array(repeating:[1,2],count:100_001)),("color",[2,0,0,1]),("color",[-1,0,0,1]),("color",[0,0,0]),("width",0),("width",-1),("width",1001)] {
  var x=valid;x[key]=value;invalid.append(data(x))
 }
 for input in invalid {assert(MarkClipboard.decode(input)==nil)}
 checks.append("AUT-01 malformed/empty/unknown tool/oversized/illegal points colors widths rejected (16 payloads)")
 for points in [[NSPoint(x:-500,y:-600),NSPoint(x:-100,y:-100)],[NSPoint(x:1_000_000,y:1_000_000),NSPoint(x:999999,y:999999)],[NSPoint(x:-1000000,y:-1000000)],[NSPoint(x:900,y:800),NSPoint(x:1200,y:1000)]] {
  let mark=Mark(tool:.box,points:points,color:.red,width:4);assert(MarkClipboard.decode(MarkClipboard.encode(mark)) != nil);assert(c.pasteMark(mark,offset:20));assert(c.imageData() != nil);_ = c.hitMark(.zero)
  assert(c.marks.last!.points.allSatisfy{$0.x.isFinite && $0.y.isFinite})
 }
 checks.append("AUT-02 negative/outside/extreme/single-point annotation imports render and hit-test without overflow; oversized bounds clip")
 c.setImage(base);let mark=Mark(tool:.box,points:[NSPoint(x:650,y:400),NSPoint(x:790,y:490)],color:.red,width:4)
 for i in 1...30 {assert(c.pasteMark(mark,offset:CGFloat(i*20)));assert(c.marks.count==i);assert(c.markBounds(c.marks.last!).maxX<=800 && c.markBounds(c.marks.last!).maxY<=500)}
 checks.append("AUT-03 30 consecutive editable pastes clamp at canvas edges; counts and finite coordinates verified")
 c.setImage(base)
 var before:[Data]=[],after:[Data]=[]
 for i in 0..<120 {
  before.append(c.imageData()!)
  switch i%6 {
  case 0:c.checkpoint();c.marks.append(Mark(tool:.box,points:[NSPoint(x:20,y:20),NSPoint(x:100+i,y:100)],color:.red,width:3))
  case 1:c.checkpoint();if !c.marks.isEmpty {c.marks[0].points=c.marks[0].points.map{NSPoint(x:$0.x+1,y:$0.y+2)}}
  case 2:c.checkpoint();if !c.marks.isEmpty {c.marks[0].color = .blue}
  case 3:c.checkpoint();if !c.marks.isEmpty {c.marks.removeLast()}
  case 4:c.resizeCanvas(to:NSRect(x:1,y:1,width:c.image!.size.width-1,height:c.image!.size.height-1))
  default:_ = try c.rotateImage(angle:90)
  }
  after.append(c.imageData()!)
 }
 assert(c.history.count==40)
 for i in stride(from:119,through:80,by:-1){c.undoEdit();assert(c.imageData()==before[i])}
 assert(c.history.isEmpty);let oldest=c.imageData();c.undoEdit();assert(c.imageData()==oldest)
 for i in 80..<120 {c.redoEdit();assert(c.imageData()==after[i])}
 checks.append("AUT-04 120 mixed draw/move/color/delete/crop/rotate edits; last40 undo/redo PNG snapshots exact; history limit40")
 for size in [NSSize(width:1,height:1),NSSize(width:40000,height:1),NSSize(width:40000,height:1500)] {
  autoreleasepool {let v=Canvas(frame:.zero);v.setImage(image(2,2));v.resizeCanvas(to:NSRect(origin:.zero,size:size));assert(v.image!.size==size)}
 }
 c.setImage(base);let old=c.imageData();for size in [NSSize(width:40001,height:1),NSSize(width:40000,height:1501),NSSize(width:0,height:1)] {c.resizeCanvas(to:NSRect(origin:.zero,size:size));assert(c.imageData()==old)}
 checks.append("AUT-06 legal1px/40000px/60M canvas allocations and over-limit no-op; no original mutation")
 for angle:Double in [0,0.1,-0.1,17.3,-17.3,45,-45,90,-90,180,-180,270,-270,360,-360] {
  c.setImage(base);let changed=try c.rotateImage(angle:angle);assert(changed == (angle != 0 && abs(angle) != 360));if changed {let expected=RotationRenderer.outputSize(base.size,angle:angle,autoCrop:false);assert(c.image!.size==expected);c.undoEdit();assert(c.imageData()==old)}
 }
 checks.append("AUT-07 all specified signed fractional/cardinal angle matrix; dimensions and undo baseline exact")
 c.setImage(base);c.marks=[mark];let original=c.imageData(),history=c.history.count
 for angle in [Double.nan,Double.infinity,-Double.infinity,361,-361] {do{_ = try c.rotateImage(angle:angle);assertionFailure()}catch{};assert(c.imageData()==original && c.history.count==history && c.marks.count==1)}
 checks.append("AUT-09 NaN/infinity/out-of-range angles reject without changing pixels annotations or history")
 // Renderer limit and real near-limit memory allocation run without user images.
 let large=image(10000,5999)
 try autoreleasepool {let rotated=try RotationRenderer.render(large,angle:90,background:.white,autoCrop:false);assert(rotated.size==NSSize(width:5999,height:10000))}
 do{_ = try RotationRenderer.render(NSImage(size:NSSize(width:40001,height:1)),angle:0,background:.white,autoCrop:false);assertionFailure()}catch{}
 checks.append("ROT-05 near60M populated-source90deg rotation completed; over-dimension rejected (process peak sampled externally)")
 c.setImage(base);c.marks=[Mark(tool:.highlight,points:[NSPoint(x:10,y:10),NSPoint(x:80,y:80)],color:.red,width:4),Mark(tool:.redact,points:[NSPoint(x:100,y:100),NSPoint(x:140,y:140)],color:.red,width:4)]
 let rep=NSBitmapImageRep(data:c.imageData()!)!,highlight=rep.colorAt(x:30,y:30)!.usingColorSpace(.deviceRGB)!,black=rep.colorAt(x:120,y:120)!.usingColorSpace(.deviceRGB)!
 assert(highlight.redComponent>highlight.greenComponent && highlight.alphaComponent>0.99 && black.alphaComponent>0.99 && black.redComponent<0.01)
 checks.append("EDT-02 highlight composites red over white; redaction opaque black; export pixel samples")
 for kind:NSBitmapImageRep.FileType in [.png,.jpeg] {let encoded=c.imageData(kind)!;let decoded=NSBitmapImageRep(data:encoded)!;assert(decoded.pixelsWide==800 && decoded.pixelsHigh==500)}
 let v=NSImageView(frame:NSRect(x:0,y:0,width:800,height:500));v.image=c.renderedImage();let pdf=v.dataWithPDF(inside:v.bounds);let document=PDFDocument(data:pdf)!;assert(document.pageCount==1 && document.page(at:0)!.bounds(for:.mediaBox).size==NSSize(width:800,height:500))
 checks.append("EDT-05 PNG JPEG PDF serialize/reopen dimensions; PDF one-page800x500 (save-dialog GUI separate)")
 checks += try extendedScrollBoundaryTests()
 return checks
}

func extendedScrollBoundaryTests() throws->[String] {
 func noise(_ width:Int,_ height:Int)->CGImage {
  var bytes=[UInt8](repeating:255,count:width*height*4),r:UInt64=7261
  for y in 0..<height {for x in 0..<width {r=r &* 6364136223846793005 &+ 1;let i=(y*width+x)*4;bytes[i]=UInt8(truncatingIfNeeded:r>>32);bytes[i+1]=UInt8(truncatingIfNeeded:r>>40);bytes[i+2]=UInt8(truncatingIfNeeded:r>>48)}}
  return bytes.withUnsafeMutableBytes {CGContext(data:$0.baseAddress,width:width,height:height,bitsPerComponent:8,bytesPerRow:width*4,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!.makeImage()!}
 }
 var passed:[String]=[]
 autoreleasepool {
  let src=noise(40,4300);var stitch=ScrollStitcher()
  for i in 0..<80 {assert(try! stitch.append(src.cropping(to:CGRect(x:0,y:i*50,width:40,height:100))!) == .moved(i==0 ? 100:50))}
  assert(stitch.count==80);do{_ = try stitch.append(src.cropping(to:CGRect(x:0,y:4000,width:40,height:100))!);assertionFailure()}catch{}
  assert(stitch.count==80 && stitch.totalHeight==4050 && stitch.result() != nil)
 }
 try autoreleasepool {
  let src=noise(40,40500);var stitch=ScrollStitcher()
  for i in 0..<78 {_ = try stitch.append(src.cropping(to:CGRect(x:0,y:i*500,width:40,height:1500))!)}
  assert(stitch.totalHeight==40000);do{_ = try stitch.append(src.cropping(to:CGRect(x:0,y:39000,width:40,height:1500))!);assertionFailure()}catch{}
  assert(stitch.totalHeight==40000 && stitch.result() != nil)
 }
 // Pixel-limit run allocates real frame buffers (~1 GB peak), without allocating a >60M bitmap.
 try autoreleasepool {
  let src=noise(40000,1520);var stitch=ScrollStitcher()
  _ = try stitch.append(src.cropping(to:CGRect(x:0,y:0,width:40000,height:1500))!)
  assert(stitch.totalHeight==1500)
  do{_ = try stitch.append(src.cropping(to:CGRect(x:0,y:20,width:40000,height:1500))!);assertionFailure()}catch{}
  assert(stitch.count==1 && stitch.totalHeight==1500)
 }
 passed.append("AUT-11 actual80-frame,40000-height,60M-pixel boundaries preserve prior result and reject next moved frame")
 let blank=CGContext(data:nil,width:80,height:100,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
 blank.setFillColor(NSColor.white.cgColor);blank.fill(CGRect(x:0,y:0,width:80,height:100));var stitch=ScrollStitcher();let frame=blank.makeImage()!;_ = try stitch.append(frame);assert(try! stitch.append(frame) == .unchanged)
 for y in stride(from:0,to:100,by:10){blank.setFillColor((y%20==0 ? NSColor.black:NSColor.white).cgColor);blank.fill(CGRect(x:0,y:y,width:80,height:10))}
 let repeated=blank.makeImage()!;var repetition=ScrollStitcher();_ = try repetition.append(repeated);assert(try! repetition.append(repeated) == .unchanged)
 passed.append("AUT-10 blank/repeating images never invent displacement; existing exact-overlap and unrelated-frame tests retained")
 return passed
}
