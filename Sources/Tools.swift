import AppKit
import Vision
import NaturalLanguage
struct OCRPage {
    let text:String
    var wrapped=Set<Int>()
    var separated=Set<Int>()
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
    static func prepare(_ data:Data)->CGImage? {
        guard let src=CGImageSourceCreateWithData(data as CFData,nil),
              let image=CGImageSourceCreateImageAtIndex(src,0,nil) else{return nil}
        let width=image.width,height=image.height
        let scale=min(3600.0/Double(max(width,height)),height<=520 ? 2.0:1.25)
        let w=max(1,Int(Double(width)*scale)),h=max(1,Int(Double(height)*scale))
        let pad=20
        guard let c=CGContext(data:nil,width:w+pad*2,height:h+pad*2,bitsPerComponent:8,bytesPerRow:0,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:CGImageAlphaInfo.none.rawValue),let bytes=c.data else{return image}
        c.setFillColor(gray:1,alpha:1)
        c.fill(CGRect(x:0,y:0,width:c.width,height:c.height))
        c.interpolationQuality = .high
        c.draw(image,in:CGRect(x:pad,y:pad,width:w,height:h))
        let pixels=bytes.assumingMemoryBound(to:UInt8.self)
        let stride=c.bytesPerRow
        var bins=[Int](repeating:0,count:256)
        for y in pad..<pad+h {
            let row=pixels.advanced(by:y*stride+pad)
            for x in 0..<w {bins[Int(row[x])]+=1}
        }
        func percentile(_ fraction:Double)->Int{
            var total=0
            for n in 0...255 {
                total+=bins[n]
                if total>Int(Double(w*h)*fraction){return n}
            }
            return 255
        }
        let invert=percentile(0.5)<115
        if invert {
            for y in pad..<pad+h {
                let row=pixels.advanced(by:y*stride+pad)
                for x in 0..<w {row[x]=255-row[x]}
            }
        }
        return c.makeImage()
    }
    static let visionLanguages=["ko-KR","en-US","ja-JP","zh-Hans","de-DE","fr-FR","es-ES"]
    static func readOCR(_ image:CGImage,_ languages:[String],_ correct:Bool,_ detect:Bool)throws->OCRPage{
        let request=VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.minimumTextHeight=0.003
        request.usesLanguageCorrection=correct
        let supported=try request.supportedRecognitionLanguages()
        request.recognitionLanguages=languages.filter{supported.contains($0)}
        request.automaticallyDetectsLanguage=detect
        try VNImageRequestHandler(cgImage:image).perform([request])
        // Vision may split the small timestamp from the nickname on its left.
        let tokens=(request.results ?? []).compactMap{item -> (CGRect,String)? in
            guard let value=item.topCandidates(1).first?.string else{return nil}
            return (item.boundingBox,value)
        }.sorted{$0.0.midY > $1.0.midY}
        var rows=[[(CGRect,String)]]()
        for token in tokens {
            if let ref=rows.last?.first?.0,abs(ref.midY-token.0.midY)<min(ref.height,token.0.height)*0.58 {
                rows[rows.count-1].append(token)
            }else{rows.append([token])}
        }
        let strings=rows.map{row in row.sorted{$0.0.minX<$1.0.minX}.map{$0.1}.joined(separator:" ")}
        var page=OCRPage(text:strings.joined(separator:"\n"))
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
    static func recognizePage(_ data:Data)throws->OCRPage{
        guard let image=prepare(data) else{return OCRPage(text:"")}
        let languages=visionLanguages
        let auto=try readOCR(image,languages,false,true)
        if auto.text.isEmpty {
            return try readOCR(image,languages,true,true)
        }
        // A few Korean syllables beside English can be misread as Latin letters.
        // Require agreement on part of the English before accepting a mixed result.
        if auto.text.count<=180,auto.text.allSatisfy({$0.isASCII}),auto.text.contains(" "),
           let mixed=try? readOCR(image,["ko-KR","en-US"],false,false),
           mixed.text.filter({$0 >= "가" && $0 <= "힣"}).count>=2,
           Set(auto.text.lowercased().split(whereSeparator:{$0.isWhitespace}).filter{$0.count>=3})
                .isDisjoint(with:mixed.text.lowercased().split(whereSeparator:{$0.isWhitespace})) == false {
            return mixed
        }
        return auto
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
    func warm(){
        guard !started else{return}
        started=true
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
    func read(_ data:Data)->OCRPage?{
        started=true
        guard !Task.isCancelled else{return nil}
        return autoreleasepool {try? Utility.recognizePage(data)}
    }
}
