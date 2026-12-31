import AppKit
import Vision
import NaturalLanguage
struct OCRPage {
    var text:String
    var wrapped=Set<Int>()
    var separated=Set<Int>()
    var confidence:Float=1
}
enum Utility {
    static func code(_ s:String)->Bool{
        s.range(of:#"(?m)(^\s*(?:func |def |import |let |var |const |class |SELECT |Traceback |#include |public |function |error:)|=>|[{};]\s*$|Exception:)"#,options:.regularExpression) != nil
    }
    static func tidy(_ s:String)->String{
        if let json=try? JSONSerialization.jsonObject(with:Data(s.utf8)),let d=try? JSONSerialization.data(withJSONObject:json,options:[.prettyPrinted,.sortedKeys,.withoutEscapingSlashes]){
            return String(decoding:d,as:UTF8.self)
        }
        let lines=s.replacingOccurrences(of:"\t",with:"    ").components(separatedBy:"\n")
        let n=lines.filter{!$0.trimmingCharacters(in:.whitespaces).isEmpty}.map{$0.prefix(while:{$0==" "}).count}.min() ?? 0
        return lines.map{String($0.dropFirst(n)).replacingOccurrences(of:" +$",with:"",options:.regularExpression)}.joined(separator:"\n")
    }
    static func summary(_ s:String)->String{
        let t=NLTokenizer(unit:.sentence);t.string=s
        var sentences=[String]()
        t.enumerateTokens(in:s.startIndex..<s.endIndex){range,_ in
            let text=String(s[range]).trimmingCharacters(in:.whitespacesAndNewlines)
            if !text.isEmpty {sentences.append(text)}
            return sentences.count<500
        }
        if sentences.count<2 {sentences=s.split(separator:"\n").map(String.init)}
        if sentences.count<=2 {return sentences.joined(separator:"\n")}
        let tokens=sentences.map{Set($0.lowercased().split(whereSeparator:{!$0.isLetter && !$0.isNumber}).filter{$0.count>1 && !["and","the","for","that","of","to","is","in","it","있는","하고","합니다"].contains($0)}.map{String($0.prefix(6))})}
        var frequencies=[String:Int]()
        for words in tokens {for word in words{frequencies[word,default:0]+=1}}
        let scores=tokens.enumerated().map{i,words in
            let overlap=words.reduce(0){$0+(frequencies[$1] ?? 1)-1}
            return Double(overlap)/sqrt(Double(max(1,words.count))) + (i==0 ? 1.5:0)
        }
        let ids=scores.indices.sorted{scores[$0]==scores[$1] ? $0<$1:scores[$0]>scores[$1]}
        return ids.prefix(sentences.count<6 ? 2:3).sorted().map{"• "+sentences[$0]}.joined(separator:"\n\n")
    }
    static func converted(_ s:String)->String?{
        guard s.count<64,let m=s.lowercased().firstMatch(of:#/^\s*(-?\d+(?:\.\d+)?)\s*([a-z°가-힣]+)\s*$/#),let value=Double(m.1) else{return nil}
        var result:Double,unit:String
        switch m.2 {
        case "km","킬로미터": result=value/1.609344;unit="mi"
        case "mi","miles","mile","마일":result=value*1.609344;unit="km"
        case "in","inches","inch","인치":result=value*2.54;unit="cm"
        case "cm":result=value/2.54;unit="in"
        case "ft","feet","피트":result=value*0.3048;unit="m"
        case "m","미터":result=value/0.3048;unit="ft"
        case "lbs","lb","파운드":result=value*0.45359237;unit="kg"
        case "kg":result=value/0.45359237;unit="lb"
        case "°f","f","화씨":result=(value-32)*5/9;unit="°C"
        case "°c","c","섭씨":result=value*9/5+32;unit="°F"
        case "평":result=value*400/121;unit="㎡"
        default:return nil
        }
        return result.formatted(.number.precision(.fractionLength(0...3)))+" "+unit
    }
    static func currency(_ text:String)->(Double,String)?{
        guard text.count<50 else{return nil}
        var s=text.trimmingCharacters(in:.whitespacesAndNewlines).uppercased()
        for (token,code) in [("US$","USD"),("USD","USD"),("달러","USD"),("$","USD"),("EUR","EUR"),("€","EUR"),("유로","EUR"),("JPY","JPY"),("엔","JPY"),("GBP","GBP"),("£","GBP"),("CNY","CNY"),("위안","CNY"),("CAD","CAD"),("AUD","AUD"),("KRW","KRW"),("₩","KRW"),("원","KRW")] {
            if s.hasPrefix(token) || s.hasSuffix(token) {
                if s.hasPrefix(token){s.removeFirst(token.count)}else{s.removeLast(token.count)}
                s=s.trimmingCharacters(in:.whitespaces)
                guard s.wholeMatch(of:#/(?:[0-9]+|[0-9]{1,3}(?:,[0-9]{3})+)(?:\.[0-9]+)?/#) != nil,let v=Double(s.replacingOccurrences(of:",",with:"")) else{return nil}
                return (v,code)
            }
        }
        return nil
    }
    // Pad tightly cropped chat lines, normalize dark themes and retain tiny punctuation.
    static func prepare(_ data:Data,scaleHint:Double?=nil)->CGImage? {
        guard let src=CGImageSourceCreateWithData(data as CFData,nil),
              let image=CGImageSourceCreateImageAtIndex(src,0,nil) else{return nil}
        let width=image.width,height=image.height
        let scale=min(3600.0/Double(max(width,height)),scaleHint ?? (height<=520 ? 2.0:1.25))
        let w=max(1,Int(Double(width)*scale)),h=max(1,Int(Double(height)*scale))
        let pad=20
        guard let c=CGContext(data:nil,width:w+pad*2,height:h+pad*2,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGImageAlphaInfo.none.rawValue),let bytes=c.data else{return image}
        c.setFillColor(gray:1,alpha:1)
        c.fill(CGRect(x:0,y:0,width:c.width,height:c.height))
        c.interpolationQuality = .high
        c.draw(image,in:CGRect(x:pad,y:pad,width:w,height:h))
        let pixels=bytes.assumingMemoryBound(to:UInt8.self)
        let stride=c.bytesPerRow
        // Sample the background instead of counting every enlarged pixel.
        var dark=0,samples=0
        for y in Swift.stride(from:pad,to:pad+h,by:max(1,h/60)) {
            let row=pixels.advanced(by:y*stride+pad)
            for x in Swift.stride(from:0,to:w,by:max(1,w/100)) {
                if row[x]<115 {dark+=1}
                samples+=1
            }
        }
        let invert=dark*2>samples
        if invert {
            for y in pad..<pad+h {
                let row=pixels.advanced(by:y*stride+pad)
                for x in 0..<w {row[x]=255-row[x]}
            }
        }
        return c.makeImage()
    }
    static let visionLanguages=["ko-KR","en-US","ja-JP","zh-Hans","de-DE","fr-FR","es-ES"]
    private static let supported:Set<String> = {
        let request=VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        return Set((try? request.supportedRecognitionLanguages()) ?? visionLanguages)
    }()
    static func readOCR(_ image:CGImage,_ languages:[String],_ correct:Bool,_ detect:Bool,words:[String]=[])throws->OCRPage{
        let request=VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.minimumTextHeight=0.003
        request.usesLanguageCorrection=correct
        if correct {request.customWords=words}
        request.recognitionLanguages=languages.filter{supported.contains($0)}
        request.automaticallyDetectsLanguage=detect
        try VNImageRequestHandler(cgImage:image).perform([request])
        // Vision may split the small timestamp from the nickname on its left.
        var confidence:Float=1
        let tokens=(request.results ?? []).compactMap{item -> (CGRect,String)? in
            guard let value=item.topCandidates(1).first else{return nil}
            confidence=min(confidence,value.confidence)
            return (item.boundingBox,value.string)
        }.sorted{$0.0.midY > $1.0.midY}
        var rows=[[(CGRect,String)]]()
        for token in tokens {
            if let ref=rows.last?.first?.0,abs(ref.midY-token.0.midY)<min(ref.height,token.0.height)*0.58 {
                rows[rows.count-1].append(token)
            }else{rows.append([token])}
        }
        let strings=rows.map{row in row.sorted{$0.0.minX<$1.0.minX}.map{$0.1}.joined(separator:" ")}
        var page=OCRPage(text:strings.joined(separator:"\n"))
        page.confidence=confidence
        let bounds=rows.map{$0.reduce(CGRect.null){$0.union($1.0)}}
        for i in bounds.indices.dropFirst(){
            let prev=bounds[i-1],next=bounds[i]
            let h=max(prev.height,next.height)
            let gap=prev.midY-next.midY
            let indent=abs(prev.minX-next.minX)*CGFloat(image.width)
            if gap>h*1.95 || indent>max(14,h*CGFloat(image.height)*1.3) {page.separated.insert(i)}
            else if gap<=1.72*h && prev.maxX>0.78 && prev.width>0.46 {
                page.wrapped.insert(i)
            }
        }
        return page
    }
    static func recognize(_ data:Data)throws->String {try recognizePage(data).text}
    static func suspectJapanese(_ s:String)->Bool {
        s.range(of:#"近ぼ(?:う|っ|ん)|近ぶ|ライプ(?:に行|会場|配信)|[ぁ-ヿ][|<>][ぁ-ヿ]"#,options:.regularExpression) != nil
    }
    static func recognizePage(_ data:Data,extra:[String]=[])throws->OCRPage{
        guard let image=prepare(data) else{return OCRPage(text:"")}
        let words=Array(extra.prefix(150))+Names.common
        var page=try readOCR(image,visionLanguages,false,true)
        if page.text.isEmpty {
            page=try readOCR(image,visionLanguages,true,true,words:words)
        }
        guard !Task.isCancelled,!page.text.isEmpty else{return page}
        let s=page.text
        let ascii=s.utf8.allSatisfy{$0<128}
        let kana=s.range(of:"[ぁ-ヿ]",options:.regularExpression) != nil
        let suspicious=s.range(of:#"[|=<>\\]|\b[A-Z][0-9]\b|(?:^|\s)[b-hj-zB-HJ-Z](?=\s)|(?:[a-z][A-Z]){2}"#,options:.regularExpression) != nil
        let short=s.count<=180
        let oddJapanese=kana && suspectJapanese(s)
        // A Japanese sentence between two Latin names can be misread as
        // pure ASCII. Accept the alternate read only if it restores kana
        // and retains complete Latin words and the row count.
        let names=words.filter{s.contains($0)}
        if (kana && (oddJapanese || page.confidence<0.45)) ||
            (ascii && short && !names.isEmpty && (suspicious || s.contains("&") || page.confidence<0.5 || s.contains("#"))) {
            if let retryImage=kana ? prepare(data,scaleHint:2.75):image,
               let alt=try? readOCR(retryImage,["ja-JP","en-US"],true,false,words:words),
               alt.text.range(of:"[ぁ-ヿ].*[ぁ-ヿ]",options:.regularExpression) != nil,
               alt.text.filter({$0=="\n"}).count==s.filter({$0=="\n"}).count,
               alt.confidence>=0.5, names.allSatisfy({alt.text.contains($0)}),
               alt.text.count>=s.count*2/3,alt.text.count<=s.count*3/2+2,
               !suspectJapanese(alt.text), !kana || oddJapanese || alt.confidence>page.confidence {
                page=alt
            }
        }
        if !Task.isCancelled,page.text==s,ascii,short,s.contains(" "),
           (page.confidence<0.5 || suspicious || s.count<15),
           let mixed=try? readOCR(image,["ko-KR","en-US"],false,false),
           names.allSatisfy({mixed.text.contains($0)}),
           mixed.text.filter({$0 >= "가" && $0 <= "힣"}).count>=2,
           Set(s.lowercased().split(whereSeparator:{$0.isWhitespace}).filter{$0.count>=3})
                .isDisjoint(with:mixed.text.lowercased().split(whereSeparator:{$0.isWhitespace})) == false {
            page=mixed
        }
        let spelling=extra.isEmpty ? Names.Spelling.standard:Names.Spelling(extra:extra)
        page.text=spelling.repair(page.text)
        return page
    }
}
actor FX {
    static let shared=FX()
    struct Table:Decodable {let time_last_update_unix:Double,rates:[String:Double]}
    var cache:Table?
    func quote(_ pair:(Double,String)) async throws->(String,Date){
        if cache==nil || Date().timeIntervalSince1970-(cache?.time_last_update_unix ?? 0)>86400 {
            var r=URLRequest(url:URL(string:"https://open.er-api.com/v6/latest/USD")!)
            r.timeoutInterval=12
            let (bytes,response)=try await URLSession.shared.data(for:r)
            guard (response as? HTTPURLResponse)?.statusCode==200 else {throw URLError(.badServerResponse)}
            cache=try JSONDecoder().decode(Table.self,from:bytes)
        }
        let dest=pair.1=="KRW" ? "USD":"KRW"
        guard let table=cache,let a=table.rates[pair.1],let b=table.rates[dest],a>0,b>0 else{throw URLError(.cannotDecodeRawData)}
        let amount=(pair.0*b/a).formatted(.number.precision(.fractionLength(0...(dest=="USD" ? 2:0))))
        return (amount+" "+dest,Date(timeIntervalSince1970:table.time_last_update_unix))
    }
}

// Prepare Vision locally without reading anything from the screen or clipboard.
actor RegionReader {
    static let shared=RegionReader()
    private var started=false
    // Warmup must not hold this actor while the first real capture is queued.
    // Try fixed Japanese recognition during model loading, never use a
    // Latin-only recognizer to guess CJK text.
    private var warming=false
    func warm() async {
        guard !started else{return}
        started=true
        warming=true
        await Task.detached(priority:.userInitiated){ Self.prime() }.value
        warming=false
    }
    private static func prime(){
        autoreleasepool {
            guard let canvas=CGContext(data:nil,width:280,height:64,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGImageAlphaInfo.none.rawValue) else{return}
            canvas.setFillColor(gray:1,alpha:1)
            canvas.fill(CGRect(x:0,y:0,width:280,height:64))
            let attributes:[NSAttributedString.Key:Any]=[.font:CTFontCreateWithName("Helvetica" as CFString,27,nil),.foregroundColor:CGColor(gray:0,alpha:1)]
            let label=NSAttributedString(string:"QuickAction",attributes:attributes)
            canvas.textPosition=CGPoint(x:18,y:18)
            CTLineDraw(CTLineCreateWithAttributedString(label),canvas)
            if let image=canvas.makeImage(){_=try? Utility.readOCR(image,Utility.visionLanguages,false,true)}
        }
    }
    func read(_ data:Data,extra:[String]=[])->OCRPage?{
        started=true
        guard !Task.isCancelled else{return nil}
        return autoreleasepool {
            if warming,let image=Utility.prepare(data),
               var jp=try? Utility.readOCR(image,["ja-JP","en-US"],false,false),
               jp.confidence>=0.9,!Utility.suspectJapanese(jp.text),
               jp.text.range(of:"[ぁ-ヿ].*[ぁ-ヿ]",options:.regularExpression) != nil {
                jp.text=Names.Spelling(extra:extra).repair(jp.text)
                return jp
            }
            guard !Task.isCancelled else{return nil}
            do {return try Utility.recognizePage(data,extra:extra)}
            catch {
                // Retry once with a fresh request on a transient Vision error.
                guard !Task.isCancelled else{return nil}
                return try? Utility.recognizePage(data,extra:extra)
            }
        }
    }
}
