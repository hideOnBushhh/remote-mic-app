import AppKit
let folder = URL(fileURLWithPath: CommandLine.arguments[1])
func rgb(_ hex:Int) -> NSColor {
    NSColor(srgbRed:CGFloat(hex>>16)/255,green:CGFloat((hex>>8)&255)/255,blue:CGFloat(hex&255)/255,alpha:1)
}
for n in [16,32,128,256,512] {
    for scale in [1,2] {
        let side=n*scale
        let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:side,pixelsHigh:side,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        let ctx=NSGraphicsContext(bitmapImageRep:bitmap)!
        NSGraphicsContext.current=ctx
        ctx.cgContext.scaleBy(x:CGFloat(side)/1024,y:CGFloat(side)/1024)
        let base=NSBezierPath(roundedRect:NSRect(x:88,y:88,width:848,height:848),xRadius:196,yRadius:196)
        NSGradient(colors:[rgb(0x3555A4),rgb(0x142961),rgb(0x091431)])!.draw(in:base,angle:-65)
        NSColor.white.withAlphaComponent(0.18).setStroke()
        base.lineWidth=5
        base.stroke()
        let ring=NSBezierPath(roundedRect:NSRect(x:238,y:310,width:548,height:404),xRadius:142,yRadius:142)
        ring.lineWidth=44
        rgb(0xF7FAFF).setStroke()
        ring.stroke()
        for (i,h) in [68,156,246,136,76].enumerated() {
            let wave=NSBezierPath(roundedRect:NSRect(x:CGFloat(346+i*71),y:CGFloat(512-h/2),width:48,height:CGFloat(h)),xRadius:24,yRadius:24)
            NSGradient(starting:rgb(0x42E7CA),ending:rgb(0xAEFFEA))!.draw(in:wave,angle:90)
        }
        NSGraphicsContext.restoreGraphicsState()
        let name="icon_\(n)x\(n)" + (scale==2 ? "@2x" : "") + ".png"
        try bitmap.representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent(name))
    }
}
for scale in [1,2] {
    for active in [false,true] {
        let side=18*scale
        let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:side,pixelsHigh:side,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        let ctx=NSGraphicsContext(bitmapImageRep:bitmap)!
        NSGraphicsContext.current=ctx
        ctx.cgContext.scaleBy(x:CGFloat(scale),y:CGFloat(scale))
        NSColor.black.set()
        if !active {
            let border=NSBezierPath(roundedRect:NSRect(x:0.8,y:2.5,width:16.4,height:13),xRadius:4,yRadius:4)
            border.lineWidth=1.5
            border.stroke()
        }
        for (i,h) in (active ? [6,12,17,10,5] : [3,6,9,5,3]).enumerated() {
            let width: CGFloat=active ? 2.2 : 1.45
            let x=9+CGFloat(i-2)*(active ? 3.5 : 2.55)
            NSBezierPath(roundedRect:NSRect(x:x-width/2,y:9-CGFloat(h)/2,width:width,height:CGFloat(h)),xRadius:width/2,yRadius:width/2).fill()
        }
        NSGraphicsContext.restoreGraphicsState()
        let name="StatusIcon"+(active ? "Active" : "")+"Template"+(scale==2 ? "@2x" : "")+".png"
        try bitmap.representation(using:.png,properties:[:])!.write(to:folder.deletingLastPathComponent().appendingPathComponent(name))
    }
}
