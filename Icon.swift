import AppKit
let dir=URL(fileURLWithPath:CommandLine.arguments[1])
for size in [16,32,128,256,512] {
    for scale in [1,2] {
        let n=size*scale
        let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        let context=NSGraphicsContext(bitmapImageRep:bitmap)!
        NSGraphicsContext.current=context
        context.cgContext.scaleBy(x:CGFloat(n)/1024,y:CGFloat(n)/1024)
        let bg=NSBezierPath(roundedRect:NSRect(x:92,y:92,width:840,height:840),xRadius:192,yRadius:192)
        NSGradient(starting:NSColor(srgbRed:0.10,green:0.86,blue:0.72,alpha:1),ending:NSColor(srgbRed:0,green:0.35,blue:0.43,alpha:1))!.draw(in:bg,angle:-65)
        let path=NSBezierPath()
        path.move(to:NSPoint(x:620,y:820))
        for p in [(305,468),(489,468),(405,205),(737,571),(550,571)]{path.line(to:NSPoint(x:p.0,y:p.1))}
        path.close()
        path.lineJoinStyle = .round
        path.lineWidth=34
        NSColor.white.setFill();NSColor.white.setStroke()
        path.fill();path.stroke()
        NSGraphicsContext.restoreGraphicsState()
        let file="icon_\(size)x\(size)"+(scale==2 ? "@2x":"")+".png"
        try bitmap.representation(using:.png,properties:[:])!.write(to:dir.appendingPathComponent(file))
    }
}
