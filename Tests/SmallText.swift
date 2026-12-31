import AppKit
import Vision
struct Sample {
    let message:String
    let size:CGFloat
    let dark:Bool
    func image()->Data {
        let attributes:[NSAttributedString.Key:Any]=[.font:NSFont.systemFont(ofSize:size),.foregroundColor:dark ? NSColor(white:0.86,alpha:1):.black]
        let str=message as NSString
        let bounds=str.size(withAttributes:attributes)
        let w=Int(ceil(bounds.width))+14,h=Int(ceil(bounds.height))+10
        let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:w,pixelsHigh:h,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:rep)!
        (dark ? NSColor(white:0.15,alpha:1):.white).setFill()
        NSRect(x:0,y:0,width:w,height:h).fill()
        str.draw(at:NSPoint(x:7,y:5),withAttributes:attributes)
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using:.png,properties:[:])!
    }
}
@main struct Profile {
    @MainActor static func main() throws {
        let request=VNRecognizeTextRequest()
        print(try request.supportedRecognitionLanguages().filter{$0.hasPrefix("ko") || $0.hasPrefix("ja") || $0.hasPrefix("en")})
        let cases:[(String,CGFloat,Bool)]=[("jg no f, peel for adc pls. mb",12,true),("정글 노플, 원딜 봐줘",13,true),("3분 뒤에 탑으로 와줘",10,true),("gg wp",11,true),("nice try!",11,false),("ult 30s 원딜 ㄱㄱ",13,true),("ナイス！次いこう",14,true),("Meet me at 8:30",12,false),("정글 no flash",12,true),("Hello there\nGood game",12,true),
            ("今夜は一緒に遊ぼう！",13,true),("Steamで買ったMinecraftを一緒に遊ぼう！",15,true),
            ("ClaudeとChatGPTで遊ぼう",14,true),("YouTube OpenAI GitHub Steam",14,false),
            ("田中さんとユウキくんが来たよ",14,true),("DiscordでAlexと話してたよ",13,true),
            ("明日は東京に行きます。",19,false),("Nintendo Switchで遊んでる",13,true)]
        var exact=0
        var times=[Double]()
        for (s,n,d) in cases {
            let image=Sample(message:s,size:n,dark:d).image()
            let start=ProcessInfo.processInfo.systemUptime
            do {let text=try Utility.recognize(image)
                times.append((ProcessInfo.processInfo.systemUptime-start)*1000)
                print(s.debugDescription,"->",text.debugDescription)
                if text==s {exact+=1}
            } catch {print(error.localizedDescription)}
        }
        print("Exact",exact,"/",cases.count)
        if times.count>1 {print("First ms",times[0],"warm median ms",times.dropFirst().sorted()[(times.count-1)/2])}
        // Vision varies across macOS builds. Fail on a substantial regression.
        precondition(exact*100>=cases.count*85)
    }
}
