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
        "디스코드","스팀","유튜브","마인크래프트","발로란트","오버워치","マインクラフト","ディスコード"
    ]
    static let marker = try! NSRegularExpression(pattern:#"(?i)Q\s*Z\s*(\d{1,4})\s*X\s*Q"#)
    static let handles = try! NSRegularExpression(pattern:#"(?<![A-Za-z0-9_])(?:https?://[^\s]+|@[\p{L}\p{N}_]+(?:[.-][\p{L}\p{N}_]+)*|[A-Za-z][A-Za-z0-9]*_[A-Za-z0-9_]+|[A-Z][a-z]+[A-Z][A-Za-z0-9]+|[A-Z][a-z]+\d+)(?![A-Za-z0-9_])"#)
    static let called = try! NSRegularExpression(pattern:#"(?:^|[\s,])(?:(?i:hey|hi|ask|invite|tell|ping|thanks|with|from|called|join|dm)\s+)([A-Z][a-z]{1,18})\b"#)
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
