import Foundation
import NaturalLanguage

// Replace identified spans only. Reinsert names by ID, even when the target
// language reverses their order. No name list is included in the API prompt.
struct Names {
    let masked:String
    let originals:[String]
    static let common = [
        "Discord","Steam","YouTube","Twitch","TikTok","GitHub","Spotify","Instagram",
        "Reddit","WhatsApp","Telegram","KakaoTalk","LINE","Slack","Notion","Netflix","Xcode",
        "ChatGPT","Claude","OpenAI","SideBrief","QuickAction","PlayStation","Xbox","Nintendo Switch",
        "Minecraft","VALORANT","Overwatch","Apex Legends","Fortnite","Roblox","League of Legends",
        "Stardew Valley","Genshin Impact","Elden Ring","Counter-Strike","Dead by Daylight","PUBG",
        "디스코드","스팀","유튜브","마인크래프트","발로란트","오버워치","マインクラフト","ディスコード",
        "初音ミク","Nintendo","Nintendo Switch 2","Splatoon","Pokémon","原神","ファイナルファンタジー","モンスターハンター","スプラトゥーン","ポケモン","任天堂","ソニー","ニンテンドー",
        "PS5","Steam Deck","NVIDIA","Anthropic","Gemini","MacBook","PlayStation 5"
    ]
    // Only use these substitutions on OCR, never on user-entered text.
    // Index visually confusable spellings. Require a unique dictionary hit.
    struct Spelling {
        private let index:[String:Set<String>]
        private let registered:Set<String>
        static let tokens=try! NSRegularExpression(pattern:#"(?i)(?:https?://|www\.)\S+|[\w.+-]+@[\w.-]+|[@#][\p{L}\p{N}_.-]+|[A-Za-z0-9_]+"#)
        static func key(_ s:String)->String {
            s.lowercased().replacingOccurrences(of:"l",with:"i").replacingOccurrences(of:"1",with:"i").replacingOccurrences(of:"0",with:"o")
        }
        init(extra:[String]) {
            registered=Set(extra)
            var table=[String:Set<String>]()
            for name in Names.common+extra where name.count>=3 && name.utf8.allSatisfy({$0<128}) {
                table[Self.key(name),default:[]].insert(name)
            }
            index=table
        }
        static let standard=Spelling(extra:[])
        func repair(_ text:String)->String {
            guard text.range(of:"[A-Za-z]",options:.regularExpression) != nil else{return text}
            let result=NSMutableString(string:text)
            for hit in Self.tokens.matches(in:text,range:NSRange(text.startIndex...,in:text)).reversed() where (3...64).contains(hit.range.length) {
                let token=result.substring(with:hit.range)
                guard token.first?.isLetter==true,token.allSatisfy({$0.isASCII && ($0.isLetter || $0.isNumber || $0=="_")}),
                      let matches=index[Self.key(token)],matches.count==1,let name=matches.first,token != name else{continue}
                // Keep intentional lowercase, all-caps, and identifiers with numbers.
                let diff=zip(token,name).filter{$0 != $1}
                let custom=registered.contains(name)
                guard (custom && token.first==name.first) || (token.count>=5 && token != token.lowercased() && token != token.uppercased() && token.first==name.first),
                      diff.count<=2, diff.allSatisfy({a,b in
                          a.lowercased()==b.lowercased() || ("Il1".contains(a) && "Il1".contains(b)) ||
                          ("0O".contains(a) && "0O".contains(b))
                      }) else{continue}
                result.replaceCharacters(in:hit.range,with:name)
            }
            return result as String
        }
    }
    static let marker = try! NSRegularExpression(pattern:#"(?i)Q\s*Z\s*(\d{1,4})\s*X\s*Q"#)
    static let handles = try! NSRegularExpression(pattern:#"(?<![A-Za-z0-9_])(?:https?://[^\s]+|@[A-Za-z0-9_]+(?:[.-][A-Za-z0-9_]+)*|@[\p{L}\p{N}_]+(?:[.-][\p{L}\p{N}_]+)*|[A-Za-z][A-Za-z0-9]*_[A-Za-z0-9_]+|[A-Z][a-z]+[A-Z][A-Za-z0-9]+|[A-Z][a-z]+\d+)(?![A-Za-z0-9_])"#)
    static let called = try! NSRegularExpression(pattern:#"(?:^|[\s,])(?:(?i:hey|hi|ask|invite|tell|ping|thanks|with|from|called|join|dm)\s+)([A-Z][a-z]{1,18})\b"#)
    static let japaneseName = try! NSRegularExpression(pattern:#"(?<![A-Za-z0-9_])([A-Z][a-z]{1,20})(?=さん|ちゃん|くん|と|が|は|に|へ|の|を|で|も|、|。)|(?:^|[\s、。！？「」])([ぁ-ん]{2,6})(?=さん|ちゃん|くん)"#)
    static let honorific = try! NSRegularExpression(pattern:#"([一-鿿ァ-ヿ]{2,8})(?=さん|ちゃん|くん|君)|([가-힣]{2,5})(?=님|씨)"#)
    static let avoid:Set<String>=["I","I'm","The","This","That","Hello","Hey","We","You","Have","Please","Your","Are","Just","Today","Tomorrow","What","Where","When","How","Can","My","Good","Thanks","Meet","Come","Try","Anyone","Someone","Everyone","Game","No","Yes","Do","Don't","Go","Now","Me","He","She","They","It","There","Wait","Let's","Hi","For","Nice"]
    static func custom(_ text:String)->[String] {
        text.components(separatedBy:CharacterSet(charactersIn:",，\n")).map{$0.trimmingCharacters(in:.whitespacesAndNewlines)}.filter{!$0.isEmpty && $0.count<=64}
    }
    init(_ text:String,extra:[String]=[]) {
        let all=NSRange(text.startIndex...,in:text)
        guard !text.isEmpty,text.utf8.count<24000,Self.marker.firstMatch(in:text,range:all)==nil else{masked=text;originals=[];return}
        let ns=text as NSString
        var ranges=[NSRange]()
        func add(_ range:NSRange) {
            guard range.location != NSNotFound,range.length>0,ranges.count<100,
                  !ranges.contains(where:{NSIntersectionRange($0,range).length>0}) else{return}
            ranges.append(range)
        }
        for m in Self.handles.matches(in:text,range:all){add(m.range)}
        func word(_ c:unichar)->Bool {(65...90).contains(c) || (97...122).contains(c) || (48...57).contains(c) || c==95}
        for name in Set(extra.filter{!$0.isEmpty}+Self.common).sorted(by:{$0.count>$1.count}) {
            var start=0
            while start<ns.length && ranges.count<100 {
                let r=ns.range(of:name,options:.literal,range:NSRange(location:start,length:ns.length-start))
                if r.location==NSNotFound || r.length==0 {break}
                start=NSMaxRange(r)
                if r.location>0 && word(ns.character(at:r.location)) && word(ns.character(at:r.location-1)){continue}
                if start<ns.length && word(ns.character(at:start-1)) && word(ns.character(at:start)){continue}
                add(r)
            }
        }
        for m in Self.called.matches(in:text,range:all) where !Self.avoid.contains(ns.substring(with:m.range(at:1))) {add(m.range(at:1))}
        for m in Self.japaneseName.matches(in:text,range:all) {
            let range=m.range(at:m.range(at:1).location==NSNotFound ? 2:1)
            let word=ns.substring(with:range)
            if !Self.avoid.contains(word) && !["みな","みんな","お客","たく","お母","お父","お兄","お姉"].contains(word){add(range)}
        }
        for m in Self.honorific.matches(in:text,range:all) {add(m.range)}
        if text.count<=2400,text.range(of:#"[A-Z][a-z]{2,}"#,options:.regularExpression) != nil {
            let tagger=NLTagger(tagSchemes:[.nameType])
            tagger.string=text
            tagger.enumerateTags(in:text.startIndex..<text.endIndex,unit:.word,scheme:.nameType,options:[.omitPunctuation,.omitWhitespace,.joinNames]){tag,span in
                let value=String(text[span])
                if (tag == .personalName || tag == .organizationName),value.first?.isUppercase==true,
                   !Self.avoid.contains(value),!value.contains("\n"),value.count<=60 {add(NSRange(span,in:text))}
                return true
            }
        }
        let ordered=ranges.sorted{$0.location<$1.location}
        originals=ordered.map{ns.substring(with:$0)}
        let out=NSMutableString(string:text)
        for (i,r) in ordered.enumerated().reversed(){out.replaceCharacters(in:r,with:"QZ\(i)XQ")}
        masked=out as String
    }
    func restore(_ output:String,requireAll:Bool=true)->String? {
        guard !originals.isEmpty else{return output}
        let result=NSMutableString(string:output)
        var found=Set<Int>()
        for m in Self.marker.matches(in:output,range:NSRange(output.startIndex...,in:output)).reversed(){
            guard let n=Int(result.substring(with:m.range(at:1))),originals.indices.contains(n) else{return nil}
            result.replaceCharacters(in:m.range,with:originals[n]);found.insert(n)
        }
        return !requireAll || found.count==originals.count ? result as String:nil
    }
}
